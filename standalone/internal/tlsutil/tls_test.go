package tlsutil

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLoadOrGenerateSelfSigned(t *testing.T) {
	dir := t.TempDir()
	cert, meta, err := LoadOrGenerateSelfSigned(dir)
	if err != nil {
		t.Fatalf("LoadOrGenerateSelfSigned failed: %v", err)
	}
	if len(cert.Certificate) == 0 || meta.Subject == "" || meta.ExpiresAt == "" {
		t.Fatalf("expected valid cert and metadata, got %+v", meta)
	}

	// Reload should reuse existing certificate
	_, meta2, err := LoadOrGenerateSelfSigned(dir)
	if err != nil {
		t.Fatalf("reload failed: %v", err)
	}
	if meta2.ExpiresAt != meta.ExpiresAt {
		t.Fatalf("expected certificate reuse, got %s vs %s", meta2.ExpiresAt, meta.ExpiresAt)
	}
}

func TestLoadAndValidateCustomInvalid(t *testing.T) {
	dir := t.TempDir()
	badCert := filepath.Join(dir, "bad.crt")
	badKey := filepath.Join(dir, "bad.key")
	_ = os.WriteFile(badCert, []byte("not a cert"), 0o600)
	_ = os.WriteFile(badKey, []byte("not a key"), 0o600)
	if _, _, err := LoadAndValidateCustom(badCert, badKey); err == nil {
		t.Fatal("expected error for invalid PEM files")
	}
}
