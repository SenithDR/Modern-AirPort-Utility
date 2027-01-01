package web

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
)

func TestRouterAuthSettingsAndVaultToggle(t *testing.T) {
	dir := t.TempDir()
	cfg := config.DefaultConfig(dir)
	cfg.TLSMode = config.TLSModeHTTP
	h, s, _ := crypto.HashPassword("AdminPass123!")
	cfg.WebPasswordHash = h
	cfg.WebPasswordSalt = s
	cfgPath := config.ConfigPath(dir)
	_ = config.Save(cfgPath, cfg)

	router := NewRouter(cfg, cfgPath, nil)
	handler := router.Handler()

	// Unauthenticated request rejected
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest("GET", "/api/settings/service", nil))
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 before login, got %d", rec.Code)
	}

	// Login succeeds
	loginReq := httptest.NewRequest("POST", "/api/auth/login", bytes.NewBufferString(`{"password":"AdminPass123!"}`))
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, loginReq)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 login, got %d", rec.Code)
	}
	cookies := rec.Result().Cookies()
	if len(cookies) == 0 {
		t.Fatal("expected session cookie")
	}

	// GET /api/settings/service returns default persistDevicePasswords=false
	req := httptest.NewRequest("GET", "/api/settings/service", nil)
	req.AddCookie(cookies[0])
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 settings, got %d", rec.Code)
	}
	var st map[string]any
	_ = json.Unmarshal(rec.Body.Bytes(), &st)
	if st["persistDevicePasswords"] != false {
		t.Fatalf("expected persistDevicePasswords=false, got %+v", st)
	}

	// Toggle persistDevicePasswords on
	req = httptest.NewRequest("POST", "/api/settings/device-passwords", bytes.NewBufferString(`{"persistDevicePasswords":true}`))
	req.AddCookie(cookies[0])
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 toggle on, got %d", rec.Code)
	}

	// Verify persisted to config.json
	reloaded, _, err := config.Load(cfgPath, dir)
	if err != nil || !reloaded.PersistDevicePasswords {
		t.Fatalf("expected PersistDevicePasswords persisted to config.json: %+v err=%v", reloaded, err)
	}

	// Change password via /api/settings/password
	req = httptest.NewRequest("POST", "/api/settings/password", bytes.NewBufferString(`{"currentPassword":"AdminPass123!","newPassword":"NewStrongPass99!","confirmPassword":"NewStrongPass99!"}`))
	req.AddCookie(cookies[0])
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 change password, got %d: %s", rec.Code, rec.Body.String())
	}
	if !router.auth.CheckPassword("NewStrongPass99!") {
		t.Fatal("expected new password active immediately")
	}

	// Rate limit after 5 failed attempts
	for i := 0; i < 5; i++ {
		bad := httptest.NewRequest("POST", "/api/auth/login", bytes.NewBufferString(`{"password":"wrong"}`))
		bad.RemoteAddr = "127.0.0.1:9999"
		rrec := httptest.NewRecorder()
		handler.ServeHTTP(rrec, bad)
	}
	locked := httptest.NewRequest("POST", "/api/auth/login", bytes.NewBufferString(`{"password":"wrong"}`))
	locked.RemoteAddr = "127.0.0.1:9999"
	lrec := httptest.NewRecorder()
	handler.ServeHTTP(lrec, locked)
	if lrec.Code != http.StatusTooManyRequests {
		t.Fatalf("expected 429 rate limit, got %d", lrec.Code)
	}
}
