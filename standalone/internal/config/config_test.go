package config

import (
	"os"
	"path/filepath"
	"runtime"
	"testing"
)

func TestSaveLoadAndValidate(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "config.json")

	cfg := DefaultConfig(dir)
	cfg.Port = 4242
	cfg.BindAddress = LocalhostBindAddress
	if err := Save(path, cfg); err != nil {
		t.Fatalf("Save failed: %v", err)
	}

	if runtime.GOOS != "windows" {
		info, err := os.Stat(path)
		if err != nil {
			t.Fatalf("Stat failed: %v", err)
		}
		if info.Mode().Perm() != 0o600 {
			t.Fatalf("expected 0600 permissions, got %o", info.Mode().Perm())
		}
	}

	loaded, exists, err := Load(path, dir)
	if err != nil || !exists {
		t.Fatalf("Load failed: exists=%v err=%v", exists, err)
	}
	if loaded.Port != 4242 || loaded.BindAddress != LocalhostBindAddress {
		t.Fatalf("unexpected loaded config: %+v", loaded)
	}
	if loaded.PersistDevicePasswords {
		t.Fatal("expected PersistDevicePasswords to default to false")
	}
}

func TestValidateRejectsBadValues(t *testing.T) {
	cfg := DefaultConfig(t.TempDir())
	cfg.Port = 80
	if err := cfg.Validate(); err == nil {
		t.Fatal("expected error for port < 1024")
	}
	cfg.Port = 3232
	cfg.BindAddress = "192.0.2.1"
	if err := cfg.Validate(); err == nil {
		t.Fatal("expected error for invalid bind address")
	}
	cfg.BindAddress = DefaultBindAddress
	cfg.TLSMode = TLSModeCustom
	if err := cfg.Validate(); err == nil {
		t.Fatal("expected error for custom TLS without paths")
	}
}

func TestApplyEnvOverrides(t *testing.T) {
	dir := t.TempDir()
	cfg := DefaultConfig(dir)
	t.Setenv("TARMAC_PORT", "8443")
	t.Setenv("TARMAC_BIND", "127.0.0.1")
	t.Setenv("TARMAC_TLS_MODE", "http")
	t.Setenv("TARMAC_WEB_PASSWORD", "StrongPass123!")

	if err := ApplyEnvOverrides(cfg); err != nil {
		t.Fatalf("ApplyEnvOverrides failed: %v", err)
	}
	if cfg.Port != 8443 || cfg.BindAddress != "127.0.0.1" || cfg.TLSMode != TLSModeHTTP || !cfg.HasWebPassword() {
		t.Fatalf("env overrides did not apply cleanly: %+v", cfg)
	}
}
