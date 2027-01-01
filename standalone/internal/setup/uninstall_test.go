package setup

import (
	"bytes"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

func TestRunUninstallDefaultPreservesDataAndBinary(t *testing.T) {
	dir := t.TempDir()
	dataDir := filepath.Join(dir, "data")
	_ = os.MkdirAll(dataDir, 0o700)
	_ = os.WriteFile(filepath.Join(dataDir, "config.json"), []byte("{}"), 0o600)
	binPath := filepath.Join(dir, "tarmac-service")
	_ = os.WriteFile(binPath, []byte("bin"), 0o755)

	svcCalled := false
	var out bytes.Buffer
	res, err := RunUninstall(UninstallOptions{
		DataDir:    dataDir,
		BinaryPath: binPath,
		IsTTY:      false,
		Out:        &out,
		UninstallService: func(bool) error {
			svcCalled = true
			return nil
		},
	})
	if err != nil {
		t.Fatalf("RunUninstall failed: %v", err)
	}
	if !svcCalled || !res.ServiceRemoved || res.DataPurged || res.BinaryRemoved {
		t.Fatalf("unexpected uninstall result: %+v", res)
	}
	if _, err := os.Stat(dataDir); err != nil {
		t.Fatalf("expected data dir preserved: %v", err)
	}
	if _, err := os.Stat(binPath); err != nil {
		t.Fatalf("expected binary preserved: %v", err)
	}
}

func TestRunUninstallNonInteractiveRefusesWithoutYes(t *testing.T) {
	dir := t.TempDir()
	dataDir := filepath.Join(dir, "data")
	_ = os.MkdirAll(dataDir, 0o700)

	_, err := RunUninstall(UninstallOptions{
		DataDir:   dataDir,
		PurgeData: true,
		Yes:       false,
		IsTTY:     false,
	})
	if err == nil {
		t.Fatal("expected error refusing non-interactive purge without --yes")
	}
	if _, statErr := os.Stat(dataDir); statErr != nil {
		t.Fatal("expected data dir untouched on refused purge")
	}
}

func TestRunUninstallPurgeAndRemoveBinaryWithYes(t *testing.T) {
	dir := t.TempDir()
	dataDir := filepath.Join(dir, "data")
	_ = os.MkdirAll(dataDir, 0o700)
	_ = os.WriteFile(filepath.Join(dataDir, "config.json"), []byte("{}"), 0o600)
	binPath := filepath.Join(dir, "tarmac-service")
	_ = os.WriteFile(binPath, []byte("bin"), 0o755)

	var out bytes.Buffer
	res, err := RunUninstall(UninstallOptions{
		DataDir:      dataDir,
		BinaryPath:   binPath,
		PurgeData:    true,
		RemoveBinary: true,
		Yes:          true,
		IsTTY:        false,
		Out:          &out,
		UninstallService: func(bool) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("RunUninstall failed: %v", err)
	}
	if !res.ServiceRemoved || !res.DataPurged {
		t.Fatalf("expected service removed and data purged: %+v", res)
	}
	if _, err := os.Stat(dataDir); !os.IsNotExist(err) {
		t.Fatalf("expected data dir removed, err=%v", err)
	}
	if runtime.GOOS != "windows" {
		if !res.BinaryRemoved {
			t.Fatal("expected binary removed on POSIX")
		}
		if _, err := os.Stat(binPath); !os.IsNotExist(err) {
			t.Fatalf("expected binary deleted, err=%v", err)
		}
	}
}

func TestRunUninstallInteractivePrompts(t *testing.T) {
	dir := t.TempDir()
	dataDir := filepath.Join(dir, "data")
	_ = os.MkdirAll(dataDir, 0o700)
	binPath := filepath.Join(dir, "tarmac-service")
	_ = os.WriteFile(binPath, []byte("bin"), 0o755)

	var out bytes.Buffer
	res, err := RunUninstall(UninstallOptions{
		DataDir:    dataDir,
		BinaryPath: binPath,
		IsTTY:      true,
		In:         strings.NewReader("y\nn\n"),
		Out:        &out,
		UninstallService: func(bool) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("interactive uninstall failed: %v", err)
	}
	if !res.DataPurged || res.BinaryRemoved {
		t.Fatalf("expected data purged and binary preserved, got %+v", res)
	}
}
