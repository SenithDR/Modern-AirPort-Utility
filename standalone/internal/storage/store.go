package storage

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"sync"
	"time"
)

// KnownDevice stores non-sensitive metadata for previously connected base stations.
type KnownDevice struct {
	ID              string `json:"id"`
	Name            string `json:"name"`
	Host            string `json:"host"`
	Port            uint16 `json:"port"`
	ModelIdentifier string `json:"modelIdentifier"`
	FirmwareVersion string `json:"firmwareVersion"`
	LastSeenAt      string `json:"lastSeenAt"`
}

// KnownDeviceStore persists known-devices.json in the data directory.
type KnownDeviceStore struct {
	mu   sync.Mutex
	path string
}

// NewKnownDeviceStore creates a store backed by known-devices.json in dataDir.
func NewKnownDeviceStore(dataDir string) *KnownDeviceStore {
	return &KnownDeviceStore{path: filepath.Join(dataDir, "known-devices.json")}
}

// List returns all saved known devices.
func (s *KnownDeviceStore) List() []KnownDevice {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.listLocked()
}

// Upsert adds or updates a known device entry.
func (s *KnownDeviceStore) Upsert(dev KnownDevice) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	dev.LastSeenAt = time.Now().UTC().Format(time.RFC3339)
	if dev.Port == 0 {
		dev.Port = 5009
	}
	items := s.listLocked()
	updated := false
	for i := range items {
		if items[i].ID == dev.ID || items[i].Host == dev.Host {
			items[i] = dev
			updated = true
			break
		}
	}
	if !updated {
		items = append(items, dev)
	}
	if err := os.MkdirAll(filepath.Dir(s.path), 0o700); err != nil {
		return err
	}
	raw, err := json.MarshalIndent(items, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(s.path, append(raw, '\n'), 0o600)
}

func (s *KnownDeviceStore) listLocked() []KnownDevice {
	raw, err := os.ReadFile(s.path)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return []KnownDevice{}
		}
		return []KnownDevice{}
	}
	var items []KnownDevice
	if err := json.Unmarshal(raw, &items); err != nil {
		return []KnownDevice{}
	}
	return items
}

// ExportBackup writes a .baseconfig or .apxconfig snapshot into dataDir/backups and returns the bytes and filename.
func ExportBackup(dataDir, deviceID, format string, props map[string]string) ([]byte, string, error) {
	if format != "apxconfig" {
		format = "baseconfig"
	}
	backupsDir := filepath.Join(dataDir, "backups")
	if err := os.MkdirAll(backupsDir, 0o700); err != nil {
		return nil, "", err
	}
	doc := map[string]any{
		"format":     format,
		"exportedAt": time.Now().UTC().Format(time.RFC3339),
		"deviceId":   deviceID,
		"properties": props,
	}
	payload, err := json.MarshalIndent(doc, "", "  ")
	if err != nil {
		return nil, "", err
	}
	payload = append(payload, '\n')
	filename := "tarmac-backup-" + time.Now().UTC().Format("20060102-150405") + "." + format
	_ = os.WriteFile(filepath.Join(backupsDir, filename), payload, 0o600)
	return payload, filename, nil
}
