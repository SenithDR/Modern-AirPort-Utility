package crypto

import (
	"os"
	"strings"
	"testing"
)

func TestDevicePasswordVaultLifecycle(t *testing.T) {
	dir := t.TempDir()
	v := NewDevicePasswordVault(dir)
	if v.Exists() {
		t.Fatal("vault should not exist initially")
	}

	const secret = "DeviceSecretXYZ99"
	if err := v.Save("device-1", secret); err != nil {
		t.Fatalf("Save failed: %v", err)
	}
	if !v.Exists() || v.Count() != 1 {
		t.Fatalf("expected 1 entry in vault, got exists=%v count=%d", v.Exists(), v.Count())
	}

	rawEnc, err := os.ReadFile(v.encPath)
	if err != nil {
		t.Fatalf("ReadFile vault.enc failed: %v", err)
	}
	if strings.Contains(string(rawEnc), secret) {
		t.Fatal("vault.enc must not contain plaintext device password")
	}

	loaded, err := v.LoadAll()
	if err != nil || loaded["device-1"] != secret {
		t.Fatalf("LoadAll mismatch: %+v err=%v", loaded, err)
	}

	if err := v.Clear(); err != nil {
		t.Fatalf("Clear failed: %v", err)
	}
	if v.Exists() || v.Count() != 0 {
		t.Fatal("expected vault files removed after Clear")
	}
}
