package web

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
)

func TestDiscoveredDeviceReturnsUnauthenticatedState(t *testing.T) {
	dir := t.TempDir()
	cfg := config.DefaultConfig(dir)
	cfg.TLSMode = config.TLSModeHTTP
	h, s, _ := crypto.HashPassword("AdminPass123!")
	cfg.WebPasswordHash = h
	cfg.WebPasswordSalt = s
	cfgPath := config.ConfigPath(dir)
	_ = config.Save(cfgPath, cfg)

	router := NewRouter(cfg, cfgPath, nil)
	router.mu.Lock()
	router.discovered["192.0.2.50"] = webStationDTO{
		ID:               "192.0.2.50",
		Name:             "AirPort Base Station",
		ModelIdentifier:  "AirPort10,115",
		ModelDisplayName: "AirPort Express (2nd Generation, A1392)",
		FirmwareVersion:  "7.8.1",
		IPAddress:        "192.0.2.50",
		HealthStatus:     "healthy",
		ConnectionPath:   "ethernet",
	}
	router.mu.Unlock()

	handler := router.Handler()
	loginRec := httptest.NewRecorder()
	handler.ServeHTTP(loginRec, httptest.NewRequest("POST", "/api/auth/login", strings.NewReader(`{"password":"AdminPass123!"}`)))
	cookies := loginRec.Result().Cookies()

	req := httptest.NewRequest("GET", "/api/devices/192.0.2.50/state", nil)
	req.AddCookie(cookies[0])
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for discovered device state, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), `"isAuthenticated":false`) {
		t.Fatalf("expected isAuthenticated:false in response, got %s", rec.Body.String())
	}
}

func TestPlainHTTPOnHTTPSPortRedirects(t *testing.T) {
	dir := t.TempDir()
	cfg := config.DefaultConfig(dir)
	cfg.Port = 0
	cfg.BindAddress = config.LocalhostBindAddress
	cfg.TLSMode = config.TLSModeSelfSigned
	srv := NewServer(cfg, nil, nil)
	ln, err := srv.PrepareListener()
	if err != nil {
		t.Fatalf("PrepareListener failed: %v", err)
	}
	addr := ln.Addr().String()
	go func() { _ = srv.Serve() }()
	defer func() { _ = srv.Shutdown(context.Background()) }()

	time.Sleep(50 * time.Millisecond)
	client := &http.Client{
		CheckRedirect: func(req *http.Request, via []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}
	resp, err := client.Get("http://" + addr + "/some/path")
	if err != nil {
		t.Fatalf("expected 301 redirect instead of error, got: %v", err)
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusMovedPermanently {
		t.Fatalf("expected 301, got %d", resp.StatusCode)
	}
	loc := resp.Header.Get("Location")
	if !strings.HasPrefix(loc, "https://") || !strings.HasSuffix(loc, "/some/path") {
		t.Fatalf("unexpected redirect Location: %q", loc)
	}
}
