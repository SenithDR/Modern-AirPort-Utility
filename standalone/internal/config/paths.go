package config

import (
	"os"
	"path/filepath"
	"runtime"
)

// DefaultDataDir returns the platform-appropriate persistent data directory.
func DefaultDataDir(systemScope bool) string {
	switch runtime.GOOS {
	case "windows":
		if systemScope {
			if pd := os.Getenv("ProgramData"); pd != "" {
				return filepath.Join(pd, "TarmacService")
			}
			return `C:\ProgramData\TarmacService`
		}
		if lad := os.Getenv("LocalAppData"); lad != "" {
			return filepath.Join(lad, "TarmacService")
		}
		if home, err := os.UserHomeDir(); err == nil {
			return filepath.Join(home, "AppData", "Local", "TarmacService")
		}
		return filepath.Join(".", "tarmac-data")
	case "darwin":
		if systemScope {
			return "/Library/Application Support/TarmacService"
		}
		if home, err := os.UserHomeDir(); err == nil {
			return filepath.Join(home, "Library", "Application Support", "TarmacService")
		}
		return filepath.Join(".", "tarmac-data")
	default:
		if systemScope {
			return "/var/lib/tarmac-service"
		}
		if xdg := os.Getenv("XDG_DATA_HOME"); xdg != "" {
			return filepath.Join(xdg, "tarmac-service")
		}
		if home, err := os.UserHomeDir(); err == nil {
			return filepath.Join(home, ".local", "share", "tarmac-service")
		}
		return filepath.Join(".", "tarmac-data")
	}
}

// ConfigPath returns the config.json path inside dataDir.
func ConfigPath(dataDir string) string {
	return filepath.Join(dataDir, "config.json")
}

// TLSDir returns the directory containing generated self-signed TLS files.
func TLSDir(dataDir string) string {
	return filepath.Join(dataDir, "tls")
}

// LogsDir returns the directory containing error-only JSONL logs.
func LogsDir(dataDir string) string {
	return filepath.Join(dataDir, "logs")
}

// BackupsDir returns the directory containing exported backup files.
func BackupsDir(dataDir string) string {
	return filepath.Join(dataDir, "backups")
}

// KnownDevicesPath returns the path to known-devices.json.
func KnownDevicesPath(dataDir string) string {
	return filepath.Join(dataDir, "known-devices.json")
}
