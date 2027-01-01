package config

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
)

const (
	CurrentSchemaVersion    = 1
	DefaultPort          uint16 = 3232
	MinPort              uint16 = 1024
	MaxPort              uint16 = 65535
	DefaultBindAddress          = "0.0.0.0"
	LocalhostBindAddress        = "127.0.0.1"
	TLSModeSelfSigned           = "self-signed"
	TLSModeCustom               = "custom"
	TLSModeHTTP                 = "http"
	DefaultLogMaxAgeDays        = 14
	DefaultLogMaxTotalBytes int64 = 10 * 1024 * 1024
)

// StandaloneServiceConfig represents persistent service settings stored in config.json.
type StandaloneServiceConfig struct {
	SchemaVersion          int    `json:"schemaVersion"`
	Port                   uint16 `json:"port"`
	BindAddress            string `json:"bindAddress"`
	TLSMode                string `json:"tlsMode"`
	TLSCertPath            string `json:"tlsCertPath"`
	TLSKeyPath             string `json:"tlsKeyPath"`
	WebPasswordHash        string `json:"webPasswordHash"`
	WebPasswordSalt        string `json:"webPasswordSalt"`
	PersistDevicePasswords bool   `json:"persistDevicePasswords"`
	DataDir                string `json:"dataDir"`
	LogMaxAgeDays          int    `json:"logMaxAgeDays"`
	LogMaxTotalBytes       int64  `json:"logMaxTotalBytes"`
	UpdatedAt              string `json:"updatedAt"`
}

// DefaultConfig returns a valid baseline configuration for dataDir.
func DefaultConfig(dataDir string) *StandaloneServiceConfig {
	return &StandaloneServiceConfig{
		SchemaVersion:          CurrentSchemaVersion,
		Port:                   DefaultPort,
		BindAddress:            DefaultBindAddress,
		TLSMode:                TLSModeSelfSigned,
		PersistDevicePasswords: false,
		DataDir:                dataDir,
		LogMaxAgeDays:          DefaultLogMaxAgeDays,
		LogMaxTotalBytes:       DefaultLogMaxTotalBytes,
		UpdatedAt:              time.Now().UTC().Format(time.RFC3339),
	}
}

// HasWebPassword reports whether a Web UI password hash has been configured.
func (c *StandaloneServiceConfig) HasWebPassword() bool {
	return strings.TrimSpace(c.WebPasswordHash) != "" && strings.TrimSpace(c.WebPasswordSalt) != ""
}

// Validate checks schema, port range, bind address, TLS mode, and retention bounds.
func (c *StandaloneServiceConfig) Validate() error {
	if c.SchemaVersion != CurrentSchemaVersion {
		return fmt.Errorf("unsupported configuration schema version: %d", c.SchemaVersion)
	}
	if c.Port < MinPort || c.Port > MaxPort {
		return fmt.Errorf("port %d is out of range (%d to %d)", c.Port, MinPort, MaxPort)
	}
	if c.BindAddress != DefaultBindAddress && c.BindAddress != LocalhostBindAddress {
		return fmt.Errorf("bind address must be %s or %s", DefaultBindAddress, LocalhostBindAddress)
	}
	switch c.TLSMode {
	case TLSModeSelfSigned, TLSModeHTTP:
	case TLSModeCustom:
		if strings.TrimSpace(c.TLSCertPath) == "" || strings.TrimSpace(c.TLSKeyPath) == "" {
			return errors.New("custom TLS mode requires both certificate and private key paths")
		}
	default:
		return fmt.Errorf("unsupported TLS mode: %s", c.TLSMode)
	}
	if c.LogMaxAgeDays <= 0 {
		c.LogMaxAgeDays = DefaultLogMaxAgeDays
	}
	if c.LogMaxTotalBytes <= 0 {
		c.LogMaxTotalBytes = DefaultLogMaxTotalBytes
	}
	return nil
}

// Load reads config.json if it exists (returning DefaultConfig and exists=false if missing).
func Load(path string, dataDir string) (*StandaloneServiceConfig, bool, error) {
	if path == "" {
		path = ConfigPath(dataDir)
	}
	data, err := os.ReadFile(path)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return DefaultConfig(dataDir), false, nil
		}
		return nil, false, fmt.Errorf("could not read configuration file: %w", err)
	}
	cfg := DefaultConfig(dataDir)
	if err := json.Unmarshal(data, cfg); err != nil {
		return nil, true, fmt.Errorf("configuration file is not valid JSON: %w", err)
	}
	if cfg.DataDir == "" {
		cfg.DataDir = dataDir
	}
	if err := cfg.Validate(); err != nil {
		return nil, true, err
	}
	return cfg, true, nil
}

// Save atomically writes config.json with restrictive 0600 permissions.
func Save(path string, cfg *StandaloneServiceConfig) error {
	if cfg.SchemaVersion == 0 {
		cfg.SchemaVersion = CurrentSchemaVersion
	}
	if err := cfg.Validate(); err != nil {
		return err
	}
	if path == "" {
		path = ConfigPath(cfg.DataDir)
	}
	cfg.UpdatedAt = time.Now().UTC().Format(time.RFC3339)

	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return fmt.Errorf("could not create configuration directory: %w", err)
	}

	payload, err := json.MarshalIndent(cfg, "", "  ")
	if err != nil {
		return fmt.Errorf("could not encode configuration: %w", err)
	}
	payload = append(payload, '\n')

	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, payload, 0o600); err != nil {
		return fmt.Errorf("could not write temporary configuration file: %w", err)
	}
	if err := os.Chmod(tmp, 0o600); err != nil {
		_ = os.Remove(tmp)
		return fmt.Errorf("could not set configuration file permissions: %w", err)
	}
	if err := os.Rename(tmp, path); err != nil {
		_ = os.Remove(tmp)
		return fmt.Errorf("could not finalize configuration file: %w", err)
	}
	return nil
}

// ApplyEnvOverrides applies TARMAC_* environment variables onto cfg.
func ApplyEnvOverrides(cfg *StandaloneServiceConfig) error {
	if v := strings.TrimSpace(os.Getenv("TARMAC_DATA_DIR")); v != "" {
		cfg.DataDir = v
	}
	if v := strings.TrimSpace(os.Getenv("TARMAC_PORT")); v != "" {
		n, err := strconv.Atoi(v)
		if err != nil || n < int(MinPort) || n > int(MaxPort) {
			return fmt.Errorf("invalid TARMAC_PORT value %q (must be between %d and %d)", v, MinPort, MaxPort)
		}
		cfg.Port = uint16(n)
	}
	if v := strings.TrimSpace(os.Getenv("TARMAC_BIND")); v != "" {
		if v != DefaultBindAddress && v != LocalhostBindAddress {
			return fmt.Errorf("invalid TARMAC_BIND value %q (use %s or %s)", v, DefaultBindAddress, LocalhostBindAddress)
		}
		cfg.BindAddress = v
	}
	if v := strings.TrimSpace(strings.ToLower(os.Getenv("TARMAC_TLS_MODE"))); v != "" {
		switch v {
		case TLSModeSelfSigned, TLSModeCustom, TLSModeHTTP:
			cfg.TLSMode = v
		default:
			return fmt.Errorf("invalid TARMAC_TLS_MODE value %q (use self-signed, custom, or http)", v)
		}
	}
	if v := strings.TrimSpace(os.Getenv("TARMAC_TLS_CERT")); v != "" {
		cfg.TLSCertPath = v
	}
	if v := strings.TrimSpace(os.Getenv("TARMAC_TLS_KEY")); v != "" {
		cfg.TLSKeyPath = v
	}
	if pw := os.Getenv("TARMAC_WEB_PASSWORD"); pw != "" {
		if len(pw) < crypto.MinPasswordLength {
			return fmt.Errorf("TARMAC_WEB_PASSWORD must be at least %d characters", crypto.MinPasswordLength)
		}
		hashHex, saltHex, err := crypto.HashPassword(pw)
		if err != nil {
			return fmt.Errorf("could not hash TARMAC_WEB_PASSWORD: %w", err)
		}
		cfg.WebPasswordHash = hashHex
		cfg.WebPasswordSalt = saltHex
	}
	return cfg.Validate()
}
