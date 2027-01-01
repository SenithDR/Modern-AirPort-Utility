package setup

import (
	"bytes"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
)

func TestWizardPortConflictAndPasswordValidation(t *testing.T) {
	dir := t.TempDir()
	// Input: exposure 1 (LAN), replacement port 4444, TLS 1 (self-signed), don't install service
	input := strings.NewReader("1\n4444\n1\nn\n")
	var out bytes.Buffer

	pwSeq := []string{"short", "short", "ValidPass99", "Mismatch99", "ValidPass99", "ValidPass99"}
	pwIdx := 0

	res, err := Run(Options{
		DataDir: dir,
		In:      input,
		Out:     &out,
		IsTTY:   true,
		ReadPassword: func(prompt string) (string, error) {
			pw := pwSeq[pwIdx]
			pwIdx++
			return pw, nil
		},
		PortChecker: func(bind string, port uint16) bool {
			return port != 3232
		},
	})
	if err != nil {
		t.Fatalf("Run failed: %v\nOutput:\n%s", err, out.String())
	}
	if res.Config.Port != 4444 {
		t.Fatalf("expected port 4444, got %d", res.Config.Port)
	}
	if !res.Config.HasWebPassword() {
		t.Fatal("expected password hash to be saved")
	}
	if strings.Contains(out.String(), "ValidPass99") {
		t.Fatal("password must never be echoed in output")
	}
	if !strings.Contains(out.String(), "already in use") {
		t.Fatal("expected port conflict message in output")
	}
}

func TestWizardPreservesExistingDataOnReconfigure(t *testing.T) {
	dir := t.TempDir()
	cfgPath := config.ConfigPath(dir)
	initial := config.DefaultConfig(dir)
	initial.WebPasswordHash = "existinghash"
	initial.WebPasswordSalt = "existingsalt"
	if err := config.Save(cfgPath, initial); err != nil {
		t.Fatalf("Save initial failed: %v", err)
	}
	knownPath := config.KnownDevicesPath(dir)
	_ = os.WriteFile(knownPath, []byte(`[{"id":"dev1"}]`), 0o600)
	_ = os.MkdirAll(config.BackupsDir(dir), 0o700)
	backupFile := filepath.Join(config.BackupsDir(dir), "sample.apxconfig")
	_ = os.WriteFile(backupFile, []byte("backup"), 0o600)

	input := strings.NewReader("2\n\nY\n3\nn\n")
	var out bytes.Buffer
	res, err := Run(Options{
		DataDir:     dir,
		In:          input,
		Out:         &out,
		IsTTY:       true,
		PortChecker: func(string, uint16) bool { return true },
	})
	if err != nil {
		t.Fatalf("Reconfigure failed: %v", err)
	}
	if !res.Reconfigured || res.Config.BindAddress != config.LocalhostBindAddress || res.Config.TLSMode != config.TLSModeHTTP {
		t.Fatalf("unexpected reconfigure result: %+v", res.Config)
	}
	if _, err := os.Stat(knownPath); err != nil {
		t.Fatalf("expected known-devices.json preserved: %v", err)
	}
	if _, err := os.Stat(backupFile); err != nil {
		t.Fatalf("expected backup file preserved: %v", err)
	}
}

func TestWizardNonInteractiveGuard(t *testing.T) {
	_, err := Run(Options{DataDir: t.TempDir(), IsTTY: false})
	if !errors.Is(err, ErrNonInteractive) {
		t.Fatalf("expected ErrNonInteractive, got %v", err)
	}
}
