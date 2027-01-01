package web

import (
	"encoding/json"
	"net/http"
	"strings"
	"sync"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
)

// ErrorEnvelope matches the standard Tarmac JSON error response format.
type ErrorEnvelope struct {
	Error ErrorDetail `json:"error"`
}

// ErrorDetail carries user-friendly plain-language error fields.
type ErrorDetail struct {
	Code        string `json:"code"`
	UserTitle   string `json:"userTitle"`
	UserMessage string `json:"userMessage"`
	NextStep    string `json:"nextStep"`
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func writeJSONError(w http.ResponseWriter, status int, code, title, msg, next string) {
	writeJSON(w, status, ErrorEnvelope{
		Error: ErrorDetail{
			Code:        code,
			UserTitle:   title,
			UserMessage: msg,
			NextStep:    next,
		},
	})
}

// SetupLock guards protected routes until an initial Web UI password is created.
type SetupLock struct {
	mu      sync.RWMutex
	cfg     *config.StandaloneServiceConfig
	cfgPath string
	onReady func(hashHex, saltHex string)
}

// NewSetupLock creates a SetupLock tied to cfg and its save path.
func NewSetupLock(cfg *config.StandaloneServiceConfig, cfgPath string, onReady func(hashHex, saltHex string)) *SetupLock {
	return &SetupLock{
		cfg:     cfg,
		cfgPath: cfgPath,
		onReady: onReady,
	}
}

// IsSetupRequired reports whether initial password setup has not yet been completed.
func (s *SetupLock) IsSetupRequired() bool {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return !s.cfg.HasWebPassword()
}

// HandleStatus serves GET /api/setup/status.
func (s *SetupLock) HandleStatus(w http.ResponseWriter, r *http.Request) {
	s.mu.RLock()
	req := !s.cfg.HasWebPassword()
	mode := s.cfg.TLSMode
	s.mu.RUnlock()
	writeJSON(w, http.StatusOK, map[string]any{
		"setupRequired": req,
		"tlsMode":       mode,
	})
}

// HandleSetup serves POST /api/setup (permanently locked once a password hash exists).
func (s *SetupLock) HandleSetup(w http.ResponseWriter, r *http.Request, issueSession func(w http.ResponseWriter)) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if s.cfg.HasWebPassword() {
		writeJSONError(
			w,
			http.StatusForbidden,
			"SETUP_ALREADY_COMPLETED",
			"Setup Already Completed",
			"The Web UI password has already been configured.",
			"Sign in using your existing Web UI password.",
		)
		return
	}

	var body struct {
		Password        string `json:"password"`
		ConfirmPassword string `json:"confirmPassword"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "INVALID_REQUEST", "Invalid Setup Request", "Please submit a valid password and confirmation.", "Reload the page and try again.")
		return
	}
	if err := crypto.ValidatePasswordPair(body.Password, body.ConfirmPassword); err != nil {
		writeJSONError(w, http.StatusBadRequest, "WEAK_PASSWORD", "Password Not Accepted", err.Error(), "Enter a password of at least 8 characters and confirm it identically.")
		return
	}

	hashHex, saltHex, err := crypto.HashPassword(body.Password)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "HASH_FAILED", "Setup Failed", "Could not secure your password right now.", "Try again in a moment.")
		return
	}
	s.cfg.WebPasswordHash = hashHex
	s.cfg.WebPasswordSalt = saltHex
	if err := config.Save(s.cfgPath, s.cfg); err != nil {
		s.cfg.WebPasswordHash = ""
		s.cfg.WebPasswordSalt = ""
		writeJSONError(w, http.StatusInternalServerError, "SAVE_FAILED", "Could Not Save Configuration", "The service could not write its configuration file.", "Check write permissions on the data directory.")
		return
	}

	if s.onReady != nil {
		s.onReady(hashHex, saltHex)
	}
	if issueSession != nil {
		issueSession(w)
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"ok":            true,
		"setupRequired": false,
	})
}

// Middleware blocks protected API routes with 423 Locked while setupRequired is true.
func (s *SetupLock) Middleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		p := r.URL.Path
		if s.IsSetupRequired() && strings.HasPrefix(p, "/api/") &&
			p != "/api/setup/status" && p != "/api/setup" && p != "/api/auth/session" {
			writeJSONError(
				w,
				http.StatusLocked,
				"SETUP_REQUIRED",
				"Initial Setup Required",
				"Create a Web UI password before accessing device management.",
				"Complete the first-run setup form in your browser.",
			)
			return
		}
		next.ServeHTTP(w, r)
	})
}
