package web

import (
	"bufio"
	"context"
	"crypto/tls"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/http"
	"strings"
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
// When TLS is enabled, plaintext HTTP requests on the same port automatically receive a 301 redirect to HTTPS.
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
			NextProtos:   []string{"http/1.1"},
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
			NextProtos:   []string{"http/1.1"},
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
		ln = &httpRedirectTLSListener{
			Listener: ln,
			tlsCfg:   tlsCfg,
			port:     s.cfg.Port,
		}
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

// httpRedirectTLSListener peeks the first byte of each incoming connection.
// TLS ClientHello (0x16) is handed seamlessly to tls.Server.
// Plaintext HTTP requests receive an immediate 301 redirect to https:// without any error.
type httpRedirectTLSListener struct {
	net.Listener
	tlsCfg *tls.Config
	port   uint16
	conns  chan net.Conn
	done   chan struct{}
	errMu  sync.Mutex
	err    error
	once   sync.Once
}

type bufferedConn struct {
	net.Conn
	r *bufio.Reader
}

func (b *bufferedConn) Read(p []byte) (int, error) {
	return b.r.Read(p)
}

func (l *httpRedirectTLSListener) start() {
	l.once.Do(func() {
		l.conns = make(chan net.Conn, 64)
		l.done = make(chan struct{})
		go func() {
			for {
				raw, err := l.Listener.Accept()
				if err != nil {
					l.errMu.Lock()
					l.err = err
					l.errMu.Unlock()
					close(l.done)
					return
				}
				go func(c net.Conn) {
					br := bufio.NewReader(c)
					// Generous deadline so Safari's Local Network permission prompt never times out the peek.
					_ = c.SetReadDeadline(time.Now().Add(15 * time.Second))
					peeked, perr := br.Peek(1)
					_ = c.SetReadDeadline(time.Time{})
					if perr != nil {
						_ = c.Close()
						return
					}
					if peeked[0] == 0x16 {
						tlsConn := tls.Server(&bufferedConn{Conn: c, r: br}, l.tlsCfg)
						select {
						case l.conns <- tlsConn:
						case <-l.done:
							_ = tlsConn.Close()
						}
						return
					}
					redirectPlainHTTPToHTTPS(c, br, l.port)
				}(raw)
			}
		}()
	})
}

func (l *httpRedirectTLSListener) Accept() (net.Conn, error) {
	l.start()
	select {
	case c := <-l.conns:
		return c, nil
	case <-l.done:
		l.errMu.Lock()
		err := l.err
		l.errMu.Unlock()
		if err != nil {
			return nil, err
		}
		return nil, net.ErrClosed
	}
}

func redirectPlainHTTPToHTTPS(conn net.Conn, br *bufio.Reader, port uint16) {
	defer conn.Close()
	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))
	req, err := http.ReadRequest(br)
	if err != nil {
		return
	}
	host := strings.TrimSpace(req.Host)
	if host == "" {
		host = fmt.Sprintf("localhost:%d", port)
	}
	target := "https://" + host + req.URL.RequestURI()
	resp := fmt.Sprintf("HTTP/1.1 301 Moved Permanently\r\nLocation: %s\r\nConnection: close\r\nContent-Length: 0\r\n\r\n", target)
	_, _ = conn.Write([]byte(resp))
}
