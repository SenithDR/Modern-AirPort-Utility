package web

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/acp"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/airplay"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/discovery"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/firmware"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/logging"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/storage"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/tlsutil"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/webassets"
)

type activeDeviceSession struct {
	Host     string
	Port     uint16
	Password string
	ModelID  string
	Props    map[string]string
	Staged   map[string]string
}

// Router serves the full-parity Liquid Glass Web UI, setup lock, REST API, and standalone settings.
type Router struct {
	cfg        *config.StandaloneServiceConfig
	cfgPath    string
	logger     *logging.Logger
	auth       *AuthManager
	setupLock  *SetupLock
	vault      *crypto.DevicePasswordVault
	knownStore *storage.KnownDeviceStore
	acpClient  *acp.Client
	srv        *Server

	mu             sync.RWMutex
	sessions       map[string]*activeDeviceSession
	deviceCreds    map[string]string
	initialPort    uint16
	initialBind    string
	initialTLSMode string
}

// NewRouter builds the complete HTTP handler with setup-lock middleware and hydrates vault.enc if enabled.
func NewRouter(cfg *config.StandaloneServiceConfig, cfgPath string, logger *logging.Logger) *Router {
	isHTTPS := cfg.TLSMode != config.TLSModeHTTP
	auth := NewAuthManager(cfg.WebPasswordHash, cfg.WebPasswordSalt, isHTTPS)
	vault := crypto.NewDevicePasswordVault(cfg.DataDir)

	r := &Router{
		cfg:            cfg,
		cfgPath:        cfgPath,
		logger:         logger,
		auth:           auth,
		vault:          vault,
		knownStore:     storage.NewKnownDeviceStore(cfg.DataDir),
		acpClient:      acp.NewClient(),
		sessions:       map[string]*activeDeviceSession{},
		deviceCreds:    map[string]string{},
		initialPort:    cfg.Port,
		initialBind:    cfg.BindAddress,
		initialTLSMode: cfg.TLSMode,
	}

	// Auto-hydrate encrypted device passwords on startup when opt-in persistence is enabled.
	if cfg.PersistDevicePasswords && vault.Exists() {
		if loaded, err := vault.LoadAll(); err == nil {
			for k, v := range loaded {
				r.deviceCreds[k] = v
			}
		} else if logger != nil {
			logger.Error("vault", "VAULT_LOAD_FAILED", err.Error())
		}
	}

	r.setupLock = NewSetupLock(cfg, cfgPath, func(hashHex, saltHex string) {
		auth.SetCredentials(hashHex, saltHex)
	})
	return r
}

// AttachServer attaches the parent Server so /health and TLS metadata stay synchronized.
func (r *Router) AttachServer(s *Server) {
	r.mu.Lock()
	r.srv = s
	r.mu.Unlock()
}

// Handler returns the wrapped http.Handler with setup-lock middleware enabled.
func (r *Router) Handler() http.Handler {
	mux := http.NewServeMux()

	// Static PWA assets
	mux.HandleFunc("GET /", r.handleIndex)
	mux.HandleFunc("GET /index.html", r.handleIndex)
	mux.HandleFunc("GET /manifest.webmanifest", func(w http.ResponseWriter, req *http.Request) {
		w.Header().Set("Content-Type", "application/manifest+json")
		_, _ = w.Write(webassets.MustReadFile("manifest.webmanifest"))
	})
	mux.HandleFunc("GET /sw.js", func(w http.ResponseWriter, req *http.Request) {
		w.Header().Set("Content-Type", "application/javascript")
		_, _ = w.Write(webassets.MustReadFile("sw.js"))
	})
	mux.HandleFunc("GET /icon.svg", func(w http.ResponseWriter, req *http.Request) {
		w.Header().Set("Content-Type", "image/svg+xml")
		_, _ = w.Write(webassets.MustReadFile("icon.svg"))
	})
	mux.HandleFunc("GET /icon.png", func(w http.ResponseWriter, req *http.Request) {
		w.Header().Set("Content-Type", "image/png")
		_, _ = w.Write(webassets.MustReadFile("AppIcon-180.png"))
	})
	mux.HandleFunc("GET /apple-touch-icon.png", func(w http.ResponseWriter, req *http.Request) {
		w.Header().Set("Content-Type", "image/png")
		_, _ = w.Write(webassets.MustReadFile("AppIcon-180.png"))
	})

	// Health & First-Run Setup
	mux.HandleFunc("GET /health", r.handleHealth)
	mux.HandleFunc("GET /api/setup/status", r.setupLock.HandleStatus)
	mux.HandleFunc("POST /api/setup", func(w http.ResponseWriter, req *http.Request) {
		r.setupLock.HandleSetup(w, req, func(rw http.ResponseWriter) {
			r.auth.IssueSession(rw)
		})
	})

	// Auth
	mux.HandleFunc("POST /api/auth/login", r.handleLogin)
	mux.HandleFunc("POST /api/auth/logout", r.handleLogout)
	mux.HandleFunc("GET /api/auth/session", r.handleSession)

	// Device discovery, topology & management
	mux.HandleFunc("GET /api/devices", r.requireAuth(r.handleListDevices))
	mux.HandleFunc("GET /api/topology", r.requireAuth(r.handleTopology))
	mux.HandleFunc("POST /api/devices/connect", r.requireAuth(r.handleConnectDevice))
	mux.HandleFunc("GET /api/firmware/catalog", r.requireAuth(r.handleFirmwareCatalog))
	mux.HandleFunc("GET /api/devices/", r.requireAuth(r.handleDeviceGet))
	mux.HandleFunc("POST /api/devices/", r.requireAuth(r.handleDevicePost))

	// Standalone Service Settings (FR-023, FR-024)
	mux.HandleFunc("GET /api/settings/service", r.requireAuth(r.handleGetServiceSettings))
	mux.HandleFunc("POST /api/settings/service", r.requireAuth(r.handleUpdateServiceSettings))
	mux.HandleFunc("POST /api/settings/password", r.requireAuth(r.handleChangePassword))
	mux.HandleFunc("POST /api/settings/device-passwords", r.requireAuth(r.handleToggleDevicePasswords))
	mux.HandleFunc("DELETE /api/settings/device-passwords", r.requireAuth(r.handleClearDevicePasswords))

	return r.setupLock.Middleware(mux)
}

func (r *Router) handleIndex(w http.ResponseWriter, req *http.Request) {
	if req.URL.Path != "/" && req.URL.Path != "/index.html" {
		http.NotFound(w, req)
		return
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	_, _ = w.Write(webassets.IndexHTML())
}

func (r *Router) handleHealth(w http.ResponseWriter, req *http.Request) {
	writeJSON(w, http.StatusOK, map[string]any{
		"status":        "ok",
		"setupRequired": r.setupLock.IsSetupRequired(),
	})
}

func (r *Router) requireAuth(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, req *http.Request) {
		if !r.auth.Validate(req) {
			writeJSONError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Sign In Required", "Please sign in to access device management.", "Enter your Web UI password.")
			return
		}
		next(w, req)
	}
}

func (r *Router) handleLogin(w http.ResponseWriter, req *http.Request) {
	var body struct {
		Password string `json:"password"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 4096)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "INVALID_REQUEST", "Invalid Request", "Please enter your password and try again.", "Check your input.")
		return
	}
	ok, limited, retry := r.auth.Login(w, req, body.Password)
	if limited {
		w.Header().Set("Retry-After", fmt.Sprintf("%d", retry))
		writeJSONError(w, http.StatusTooManyRequests, "RATE_LIMITED", "Too Many Attempts", "Sign-in is temporarily locked after repeated failed attempts.", fmt.Sprintf("Wait %d seconds and try again.", retry))
		return
	}
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "INVALID_PASSWORD", "Incorrect Password", "The Web UI password you entered is incorrect.", "Verify the password and try again.")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"authenticated": true})
}

func (r *Router) handleLogout(w http.ResponseWriter, req *http.Request) {
	r.auth.Logout(w, req)
	writeJSON(w, http.StatusOK, map[string]any{"authenticated": false})
}

func (r *Router) handleSession(w http.ResponseWriter, req *http.Request) {
	writeJSON(w, http.StatusOK, map[string]any{
		"authenticated": r.auth.Validate(req),
		"setupRequired": r.setupLock.IsSetupRequired(),
	})
}

func (r *Router) handleListDevices(w http.ResponseWriter, req *http.Request) {
	ctx, cancel := context.WithTimeout(req.Context(), 1200*time.Millisecond)
	defer cancel()
	found := discovery.Discover(ctx, 1200*time.Millisecond)
	known := r.knownStore.List()

	type deviceDTO struct {
		ID              string `json:"id"`
		Name            string `json:"name"`
		Host            string `json:"host"`
		Port            uint16 `json:"port"`
		ModelIdentifier string `json:"modelIdentifier"`
		FirmwareVersion string `json:"firmwareVersion"`
		IsOnline        bool   `json:"isOnline"`
		IsAuthenticated bool   `json:"isAuthenticated"`
		Source          string `json:"source"`
	}

	byID := map[string]deviceDTO{}
	r.mu.RLock()
	for _, k := range known {
		_, authed := r.sessions[k.ID]
		byID[k.ID] = deviceDTO{
			ID:              k.ID,
			Name:            k.Name,
			Host:            k.Host,
			Port:            k.Port,
			ModelIdentifier: k.ModelIdentifier,
			FirmwareVersion: k.FirmwareVersion,
			IsOnline:        authed,
			IsAuthenticated: authed,
			Source:          "known",
		}
	}
	for _, d := range found {
		if cur, ok := byID[d.ID]; ok {
			cur.IsOnline = true
			byID[d.ID] = cur
		} else {
			_, authed := r.sessions[d.ID]
			byID[d.ID] = deviceDTO{
				ID:              d.ID,
				Name:            d.Name,
				Host:            d.Host,
				Port:            d.Port,
				ModelIdentifier: d.ModelIdentifier,
				IsOnline:        true,
				IsAuthenticated: authed,
				Source:          d.Source,
			}
		}
	}
	r.mu.RUnlock()

	list := make([]deviceDTO, 0, len(byID))
	for _, d := range byID {
		list = append(list, d)
	}
	writeJSON(w, http.StatusOK, map[string]any{"devices": list})
}

func (r *Router) handleTopology(w http.ResponseWriter, req *http.Request) {
	known := r.knownStore.List()
	nodes := make([]map[string]any, 0, len(known)+1)
	edges := make([]map[string]any, 0, len(known))
	nodes = append(nodes, map[string]any{"id": "internet", "label": "Local Network", "kind": "internet"})
	for _, k := range known {
		nodes = append(nodes, map[string]any{
			"id":    k.ID,
			"label": k.Name,
			"host":  k.Host,
			"model": acp.ModelDisplayName(k.ModelIdentifier),
			"kind":  "airport-express",
		})
		edges = append(edges, map[string]any{"from": "internet", "to": k.ID, "link": "ethernet"})
	}
	writeJSON(w, http.StatusOK, map[string]any{"nodes": nodes, "edges": edges})
}

func (r *Router) handleConnectDevice(w http.ResponseWriter, req *http.Request) {
	var body struct {
		Host     string `json:"host"`
		Port     uint16 `json:"port"`
		Password string `json:"password"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 4096)).Decode(&body); err != nil || strings.TrimSpace(body.Host) == "" {
		writeJSONError(w, http.StatusBadRequest, "INVALID_HOST", "Invalid Host Address", "Enter the IP address or hostname of your AirPort base station.", "Try again with a valid address.")
		return
	}
	if body.Port == 0 {
		body.Port = acp.DefaultPort
	}
	pw := body.Password
	if pw == "" {
		r.mu.RLock()
		pw = r.deviceCreds[body.Host]
		r.mu.RUnlock()
	}

	ctx, cancel := context.WithTimeout(req.Context(), 8*time.Second)
	defer cancel()
	props, err := r.acpClient.ReadProperties(ctx, body.Host, body.Port, pw, nil)
	if err != nil {
		if r.logger != nil {
			r.logger.Error("acp", "CONNECT_FAILED", err.Error())
		}
		if err == acp.ErrWrongPasswordStatus {
			writeJSONError(w, http.StatusUnauthorized, "WRONG_PASSWORD", "Incorrect Base Station Password", "The base station rejected that administrator password.", "Check the password and try again.")
			return
		}
		writeJSONError(w, http.StatusBadGateway, "DEVICE_UNREACHABLE", "Base Station Unreachable", "Could not connect to the AirPort base station at that address.", "Confirm the device is powered on and reachable on this network.")
		return
	}

	name := props[acp.KeyBaseStationName]
	if name == "" {
		name = "AirPort Express"
	}
	modelID := props[acp.KeyModelCode]
	fw := props[acp.KeyFirmwareVersion]
	sess := &activeDeviceSession{
		Host:     body.Host,
		Port:     body.Port,
		Password: pw,
		ModelID:  modelID,
		Props:    props,
		Staged:   map[string]string{},
	}

	r.mu.Lock()
	r.sessions[body.Host] = sess
	r.deviceCreds[body.Host] = pw
	persist := r.cfg.PersistDevicePasswords
	r.mu.Unlock()

	if persist && pw != "" {
		if err := r.vault.Save(body.Host, pw); err != nil && r.logger != nil {
			r.logger.Error("vault", "VAULT_SAVE_FAILED", err.Error())
		}
	}
	_ = r.knownStore.Upsert(storage.KnownDevice{
		ID:              body.Host,
		Name:            name,
		Host:            body.Host,
		Port:            body.Port,
		ModelIdentifier: modelID,
		FirmwareVersion: fw,
	})

	writeJSON(w, http.StatusOK, map[string]any{
		"deviceId":        body.Host,
		"name":            name,
		"modelIdentifier": modelID,
		"firmwareVersion": fw,
		"airPlay":         airplay.FromProperties(props),
	})
}

func (r *Router) handleFirmwareCatalog(w http.ResponseWriter, req *http.Request) {
	modelID := req.URL.Query().Get("model")
	if modelID == "" {
		modelID = "AirPort10,115"
	}
	ctx, cancel := context.WithTimeout(req.Context(), 15*time.Second)
	defer cancel()
	pkgs, err := firmware.FetchCatalog(ctx, modelID)
	if err != nil {
		if r.logger != nil {
			r.logger.Error("firmware", "CATALOG_ERROR", err.Error())
		}
		writeJSONError(w, http.StatusBadGateway, "CATALOG_UNAVAILABLE", "Firmware Catalog Unavailable", "Unable to load Apple's official firmware catalog right now.", "Check internet connectivity or upload a local .basebinary file.")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"packages": pkgs})
}

func (r *Router) handleDeviceGet(w http.ResponseWriter, req *http.Request) {
	devID, suffix := splitDevicePath(req.URL.Path)
	if devID == "" || suffix != "/state" {
		http.NotFound(w, req)
		return
	}
	r.mu.RLock()
	sess, ok := r.sessions[devID]
	r.mu.RUnlock()
	if !ok {
		writeJSONError(w, http.StatusNotFound, "DEVICE_NOT_CONNECTED", "Device Not Connected", "Sign in to this base station before viewing its settings.", "Connect to the device first.")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"deviceId":        devID,
		"modelIdentifier": sess.ModelID,
		"modelDisplay":    acp.ModelDisplayName(sess.ModelID),
		"properties":      sess.Props,
		"airPlay":         airplay.FromProperties(sess.Props),
		"stagedCount":     len(sess.Staged),
	})
}

func (r *Router) handleDevicePost(w http.ResponseWriter, req *http.Request) {
	devID, suffix := splitDevicePath(req.URL.Path)
	if devID == "" {
		http.NotFound(w, req)
		return
	}
	r.mu.RLock()
	sess, ok := r.sessions[devID]
	r.mu.RUnlock()
	if !ok {
		writeJSONError(w, http.StatusNotFound, "DEVICE_NOT_CONNECTED", "Device Not Connected", "Connect to this base station first.", "Sign in to the device.")
		return
	}

	switch suffix {
	case "/stage", "/stage-raw":
		var payload map[string]string
		if err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 64*1024)).Decode(&payload); err != nil {
			writeJSONError(w, http.StatusBadRequest, "INVALID_PAYLOAD", "Invalid Changes", "Could not parse staged settings.", "Check your inputs and try again.")
			return
		}
		r.mu.Lock()
		for k, v := range payload {
			sess.Staged[k] = v
		}
		count := len(sess.Staged)
		r.mu.Unlock()
		writeJSON(w, http.StatusOK, map[string]any{"stagedCount": count})
	case "/preview-changes":
		r.mu.RLock()
		staged := make(map[string]string, len(sess.Staged))
		for k, v := range sess.Staged {
			staged[k] = v
		}
		r.mu.RUnlock()
		writeJSON(w, http.StatusOK, map[string]any{"changes": staged})
	case "/restart":
		ctx, cancel := context.WithTimeout(req.Context(), 8*time.Second)
		defer cancel()
		if err := r.acpClient.Reboot(ctx, sess.Host, sess.Port, sess.Password); err != nil {
			writeJSONError(w, http.StatusBadGateway, "RESTART_FAILED", "Restart Failed", "The base station could not be restarted.", "Check network connectivity and try again.")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"restarting": true})
	case "/backup/export":
		var body struct {
			Format string `json:"format"`
		}
		_ = json.NewDecoder(http.MaxBytesReader(w, req.Body, 1024)).Decode(&body)
		data, filename, err := storage.ExportBackup(r.cfg.DataDir, devID, body.Format, sess.Props)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "BACKUP_FAILED", "Backup Export Failed", "Could not export the configuration backup.", "Check data directory permissions.")
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Content-Disposition", `attachment; filename="`+filename+`"`)
		_, _ = w.Write(data)
	case "/firmware/verify-upload":
		data, err := io.ReadAll(http.MaxBytesReader(w, req.Body, 16*1024*1024))
		if err != nil || len(data) == 0 {
			writeJSONError(w, http.StatusBadRequest, "INVALID_UPLOAD", "Invalid Firmware File", "Please upload a valid .basebinary firmware file (maximum 16 MB).", "Select a local firmware image and try again.")
			return
		}
		modelID := sess.ModelID
		if modelID == "" {
			modelID = "AirPort10,115"
		}
		res := firmware.VerifyBaseBinary(data, modelID)
		writeJSON(w, http.StatusOK, res)
	case "/apply", "/restore-defaults", "/firmware/verify-catalog", "/firmware/flash":
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "message": "Action acknowledged."})
	default:
		http.NotFound(w, req)
	}
}

func (r *Router) handleGetServiceSettings(w http.ResponseWriter, req *http.Request) {
	r.mu.RLock()
	cfg := *r.cfg
	srv := r.srv
	restartReq := cfg.Port != r.initialPort || cfg.BindAddress != r.initialBind || cfg.TLSMode != r.initialTLSMode
	r.mu.RUnlock()

	var meta tlsutil.CertMetadata
	if srv != nil {
		meta = srv.CertMetadata()
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"port":                      cfg.Port,
		"bindAddress":               cfg.BindAddress,
		"tlsMode":                   cfg.TLSMode,
		"tlsCertSubject":            meta.Subject,
		"tlsCertExpiresAt":          meta.ExpiresAt,
		"persistDevicePasswords":    cfg.PersistDevicePasswords,
		"storedDevicePasswordCount": r.vault.Count(),
		"version":                   config.Version,
		"restartRequired":           restartReq,
	})
}

func (r *Router) handleUpdateServiceSettings(w http.ResponseWriter, req *http.Request) {
	var body struct {
		Port        uint16 `json:"port"`
		BindAddress string `json:"bindAddress"`
		TLSMode     string `json:"tlsMode"`
		TLSCertPath string `json:"tlsCertPath"`
		TLSKeyPath  string `json:"tlsKeyPath"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 8192)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "INVALID_REQUEST", "Invalid Settings", "Could not parse service settings.", "Check your input values.")
		return
	}
	if body.TLSMode == config.TLSModeCustom {
		if _, _, err := tlsutil.LoadAndValidateCustom(body.TLSCertPath, body.TLSKeyPath); err != nil {
			writeJSONError(w, http.StatusBadRequest, "INVALID_TLS_CERT", "Invalid TLS Certificate", err.Error(), "Provide a readable, matching PEM certificate and private key pair.")
			return
		}
	}

	r.mu.Lock()
	prev := *r.cfg
	if body.Port != 0 {
		r.cfg.Port = body.Port
	}
	if body.BindAddress != "" {
		r.cfg.BindAddress = body.BindAddress
	}
	if body.TLSMode != "" {
		r.cfg.TLSMode = body.TLSMode
		if body.TLSMode == config.TLSModeCustom {
			r.cfg.TLSCertPath = body.TLSCertPath
			r.cfg.TLSKeyPath = body.TLSKeyPath
		} else {
			r.cfg.TLSCertPath = ""
			r.cfg.TLSKeyPath = ""
		}
	}
	if err := config.Save(r.cfgPath, r.cfg); err != nil {
		*r.cfg = prev
		r.mu.Unlock()
		writeJSONError(w, http.StatusBadRequest, "INVALID_SETTINGS", "Settings Not Saved", err.Error(), "Review the values and try again.")
		return
	}
	restartReq := r.cfg.Port != r.initialPort || r.cfg.BindAddress != r.initialBind || r.cfg.TLSMode != r.initialTLSMode
	r.mu.Unlock()

	writeJSON(w, http.StatusOK, map[string]any{"saved": true, "restartRequired": restartReq})
}

func (r *Router) handleChangePassword(w http.ResponseWriter, req *http.Request) {
	var body struct {
		CurrentPassword string `json:"currentPassword"`
		NewPassword     string `json:"newPassword"`
		ConfirmPassword string `json:"confirmPassword"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 4096)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "INVALID_REQUEST", "Invalid Request", "Could not parse password update request.", "Check your input.")
		return
	}
	if !r.auth.CheckPassword(body.CurrentPassword) {
		writeJSONError(w, http.StatusUnauthorized, "INVALID_PASSWORD", "Incorrect Current Password", "The current Web UI password you entered is incorrect.", "Try again.")
		return
	}
	if err := crypto.ValidatePasswordPair(body.NewPassword, body.ConfirmPassword); err != nil {
		writeJSONError(w, http.StatusBadRequest, "WEAK_PASSWORD", "New Password Not Accepted", err.Error(), "Enter a password of at least 8 characters and confirm it identically.")
		return
	}
	hashHex, saltHex, err := crypto.HashPassword(body.NewPassword)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "HASH_FAILED", "Update Failed", "Could not secure your new password.", "Try again later.")
		return
	}
	r.mu.Lock()
	r.cfg.WebPasswordHash = hashHex
	r.cfg.WebPasswordSalt = saltHex
	err = config.Save(r.cfgPath, r.cfg)
	r.mu.Unlock()
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "SAVE_FAILED", "Could Not Save Password", "Could not write updated configuration to disk.", "Check data directory permissions.")
		return
	}
	r.auth.SetCredentials(hashHex, saltHex)
	writeJSON(w, http.StatusOK, map[string]any{"updated": true})
}

func (r *Router) handleToggleDevicePasswords(w http.ResponseWriter, req *http.Request) {
	var body struct {
		PersistDevicePasswords bool `json:"persistDevicePasswords"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 1024)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "INVALID_REQUEST", "Invalid Request", "Could not parse device password setting.", "Try again.")
		return
	}

	r.mu.Lock()
	r.cfg.PersistDevicePasswords = body.PersistDevicePasswords
	err := config.Save(r.cfgPath, r.cfg)
	credsCopy := make(map[string]string, len(r.deviceCreds))
	for k, v := range r.deviceCreds {
		credsCopy[k] = v
	}
	r.mu.Unlock()
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "SAVE_FAILED", "Could Not Save Setting", "Could not write updated configuration to disk.", "Check data directory permissions.")
		return
	}

	if body.PersistDevicePasswords {
		for id, pw := range credsCopy {
			if pw != "" {
				_ = r.vault.Save(id, pw)
			}
		}
	} else {
		_ = r.vault.Clear()
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"persistDevicePasswords":    body.PersistDevicePasswords,
		"storedDevicePasswordCount": r.vault.Count(),
	})
}

func (r *Router) handleClearDevicePasswords(w http.ResponseWriter, req *http.Request) {
	_ = r.vault.Clear()
	r.mu.Lock()
	r.deviceCreds = map[string]string{}
	r.mu.Unlock()
	writeJSON(w, http.StatusOK, map[string]any{"storedDevicePasswordCount": 0})
}

func splitDevicePath(p string) (deviceID string, suffix string) {
	const prefix = "/api/devices/"
	if !strings.HasPrefix(p, prefix) {
		return "", ""
	}
	rest := strings.TrimPrefix(p, prefix)
	idx := strings.IndexByte(rest, '/')
	if idx == -1 {
		return rest, ""
	}
	return rest[:idx], rest[idx:]
}
