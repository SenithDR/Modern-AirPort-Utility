package web

import (
	"context"
	"crypto/tls"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/http"
	"sync"
	"time"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/logging"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/tlsutil"
)

// Server wraps the standalone HTTP/HTTPS server, health endpoint, and graceful shutdown.
type Server struct {
	cfg      *config.StandaloneServiceConfig
	logger   *logging.Logger
	handler  http.Handler
	httpSrv  *http.Server
	listener net.Listener
	certMeta tlsutil.CertMetadata
	mu       sync.RWMutex
}

// NewServer constructs a Server configured from cfg. If handler is nil, a default health-only mux is used.
func NewServer(cfg *config.StandaloneServiceConfig, logger *logging.Logger, handler http.Handler) *Server {
	s := &Server{
		cfg:    cfg,
		logger: logger,
	}
	if handler == nil {
		mux := http.NewServeMux()
		mux.HandleFunc("GET /health", s.HandleHealth)
		s.handler = mux
	} else {
		s.handler = handler
	}
	return s
}

// HandleHealth serves the unauthenticated readiness probe without leaking sensitive information.
func (s *Server) HandleHealth(w http.ResponseWriter, r *http.Request) {
	s.mu.RLock()
	setupReq := !s.cfg.HasWebPassword()
	s.mu.RUnlock()

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(map[string]any{
		"status":        "ok",
		"setupRequired": setupReq,
	})
}

// CertMetadata returns active TLS certificate metadata (empty in plain HTTP mode).
func (s *Server) CertMetadata() tlsutil.CertMetadata {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.certMeta
}

// PrepareListener binds the configured address/port and initializes TLS if enabled.
// Returns an error wrapping ErrPortInUse when the port is already bound.
var ErrPortInUse = errors.New("port already in use")

func (s *Server) PrepareListener() (net.Listener, error) {
	addr := fmt.Sprintf("%s:%d", s.cfg.BindAddress, s.cfg.Port)
	var tlsCfg *tls.Config

	switch s.cfg.TLSMode {
	case config.TLSModeSelfSigned:
		cert, meta, err := tlsutil.LoadOrGenerateSelfSigned(config.TLSDir(s.cfg.DataDir))
		if err != nil {
			if s.logger != nil {
				s.logger.Error("tls", "SELF_SIGNED_ERROR", err.Error())
			}
			return nil, fmt.Errorf("failed to prepare TLS certificate: %w", err)
		}
		s.mu.Lock()
		s.certMeta = meta
		s.mu.Unlock()
		tlsCfg = &tls.Config{
			MinVersion:   tls.VersionTLS12,
			Certificates: []tls.Certificate{cert},
		}
	case config.TLSModeCustom:
		cert, meta, err := tlsutil.LoadAndValidateCustom(s.cfg.TLSCertPath, s.cfg.TLSKeyPath)
		if err != nil {
			if s.logger != nil {
				s.logger.Error("tls", "CUSTOM_CERT_INVALID", err.Error())
			}
			return nil, fmt.Errorf("custom TLS certificate is invalid: %w", err)
		}
		s.mu.Lock()
		s.certMeta = meta
		s.mu.Unlock()
		tlsCfg = &tls.Config{
			MinVersion:   tls.VersionTLS12,
			Certificates: []tls.Certificate{cert},
		}
	case config.TLSModeHTTP:
		tlsCfg = nil
	default:
		return nil, fmt.Errorf("unsupported TLS mode: %s", s.cfg.TLSMode)
	}

	ln, err := net.Listen("tcp", addr)
	if err != nil {
		if s.logger != nil {
			s.logger.Error("web", "BIND_FAILED", err.Error())
		}
		return nil, fmt.Errorf("%w: could not listen on %s (%v)", ErrPortInUse, addr, err)
	}
	if tlsCfg != nil {
		ln = tls.NewListener(ln, tlsCfg)
	}

	s.mu.Lock()
	s.listener = ln
	s.httpSrv = &http.Server{
		Handler:           s.handler,
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       30 * time.Second,
		WriteTimeout:      120 * time.Second,
		IdleTimeout:       60 * time.Second,
	}
	s.mu.Unlock()
	return ln, nil
}

// Serve runs the HTTP/HTTPS server on the prepared listener until Shutdown is called.
func (s *Server) Serve() error {
	s.mu.RLock()
	ln := s.listener
	srv := s.httpSrv
	s.mu.RUnlock()
	if ln == nil || srv == nil {
		var err error
		ln, err = s.PrepareListener()
		if err != nil {
			return err
		}
		s.mu.RLock()
		srv = s.httpSrv
		s.mu.RUnlock()
	}
	err := srv.Serve(ln)
	if errors.Is(err, http.ErrServerClosed) {
		return nil
	}
	return err
}

// Shutdown gracefully stops accepting connections and waits up to ctx deadline for in-flight requests.
func (s *Server) Shutdown(ctx context.Context) error {
	s.mu.RLock()
	srv := s.httpSrv
	s.mu.RUnlock()
	if srv == nil {
		return nil
	}
	return srv.Shutdown(ctx)
}

// Addr returns the bound network address, or empty string if not yet listening.
func (s *Server) Addr() string {
	s.mu.RLock()
	defer s.mu.RUnlock()
	if s.listener == nil {
		return ""
	}
	return s.listener.Addr().String()
}
