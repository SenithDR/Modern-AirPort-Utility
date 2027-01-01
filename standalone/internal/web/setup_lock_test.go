package web

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
)

func TestSetupLockLifecycle(t *testing.T) {
	dir := t.TempDir()
	cfg := config.DefaultConfig(dir)
	cfgPath := config.ConfigPath(dir)
	lock := NewSetupLock(cfg, cfgPath, nil)

	mux := http.NewServeMux()
	srv := NewServer(cfg, nil, nil)
	mux.HandleFunc("GET /health", srv.HandleHealth)
	mux.HandleFunc("GET /api/setup/status", lock.HandleStatus)
	mux.HandleFunc("POST /api/setup", func(w http.ResponseWriter, r *http.Request) {
		lock.HandleSetup(w, r, nil)
	})
	mux.HandleFunc("GET /api/devices", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]any{"devices": []any{}})
	})
	handler := lock.Middleware(mux)

	// 1. /health reports ok and setupRequired=true
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest("GET", "/health", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 on /health, got %d", rec.Code)
	}
	var health map[string]any
	_ = json.Unmarshal(rec.Body.Bytes(), &health)
	if health["setupRequired"] != true {
		t.Fatalf("expected setupRequired=true, got %+v", health)
	}

	// 2. Protected route returns 423 Locked
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest("GET", "/api/devices", nil))
	if rec.Code != http.StatusLocked {
		t.Fatalf("expected 423 Locked before setup, got %d", rec.Code)
	}

	// 3. Short password rejected
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest("POST", "/api/setup", bytes.NewBufferString(`{"password":"short","confirmPassword":"short"}`)))
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for short password, got %d", rec.Code)
	}

	// 4. Valid setup unlocks and permanently disables POST /api/setup
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest("POST", "/api/setup", bytes.NewBufferString(`{"password":"StrongPassword99","confirmPassword":"StrongPassword99"}`)))
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 on setup, got %d: %s", rec.Code, rec.Body.String())
	}

	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest("POST", "/api/setup", bytes.NewBufferString(`{"password":"AnotherPassword99","confirmPassword":"AnotherPassword99"}`)))
	if rec.Code != http.StatusForbidden {
		t.Fatalf("expected 403 after setup already completed, got %d", rec.Code)
	}

	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest("GET", "/api/devices", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 after setup, got %d", rec.Code)
	}
}
