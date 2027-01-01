package crypto

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sync"
	"time"
)

// VaultEntry stores a single base station password inside the encrypted vault payload.
type VaultEntry struct {
	Password  string `json:"password"`
	UpdatedAt string `json:"updatedAt"`
}

type vaultPayload struct {
	SchemaVersion int                   `json:"schemaVersion"`
	Entries       map[string]VaultEntry `json:"entries"`
}

// DevicePasswordVault provides opt-in AES-256-GCM at-rest storage for base station passwords.
type DevicePasswordVault struct {
	mu      sync.Mutex
	encPath string
	keyPath string
}

// NewDevicePasswordVault returns a vault rooted in dataDir (vault.enc and vault.key).
func NewDevicePasswordVault(dataDir string) *DevicePasswordVault {
	return &DevicePasswordVault{
		encPath: filepath.Join(dataDir, "vault.enc"),
		keyPath: filepath.Join(dataDir, "vault.key"),
	}
}

// Save stores or updates the encrypted password for deviceID.
func (v *DevicePasswordVault) Save(deviceID, password string) error {
	v.mu.Lock()
	defer v.mu.Unlock()

	if deviceID == "" || password == "" {
		return errors.New("device ID and password are required")
	}
	payload, err := v.loadLocked()
	if err != nil {
		payload = vaultPayload{SchemaVersion: 1, Entries: map[string]VaultEntry{}}
	}
	if payload.Entries == nil {
		payload.Entries = map[string]VaultEntry{}
	}
	payload.Entries[deviceID] = VaultEntry{
		Password:  password,
		UpdatedAt: time.Now().UTC().Format(time.RFC3339),
	}
	return v.saveLocked(payload)
}

// LoadAll returns all stored device passwords (empty map if vault does not exist).
func (v *DevicePasswordVault) LoadAll() (map[string]string, error) {
	v.mu.Lock()
	defer v.mu.Unlock()

	out := map[string]string{}
	payload, err := v.loadLocked()
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return out, nil
		}
		return out, err
	}
	for id, entry := range payload.Entries {
		out[id] = entry.Password
	}
	return out, nil
}

// Count returns the number of entries currently stored in vault.enc.
func (v *DevicePasswordVault) Count() int {
	all, err := v.LoadAll()
	if err != nil {
		return 0
	}
	return len(all)
}

// Clear removes vault.enc and vault.key from disk immediately.
func (v *DevicePasswordVault) Clear() error {
	v.mu.Lock()
	defer v.mu.Unlock()

	var firstErr error
	for _, p := range []string{v.encPath, v.keyPath} {
		if err := os.Remove(p); err != nil && !errors.Is(err, os.ErrNotExist) && firstErr == nil {
			firstErr = err
		}
	}
	return firstErr
}

// Exists reports whether vault.enc is present on disk.
func (v *DevicePasswordVault) Exists() bool {
	_, err := os.Stat(v.encPath)
	return err == nil
}

func (v *DevicePasswordVault) loadOrCreateKeyLocked() ([]byte, error) {
	if raw, err := os.ReadFile(v.keyPath); err == nil && len(raw) == 32 {
		return raw, nil
	}
	if err := os.MkdirAll(filepath.Dir(v.keyPath), 0o700); err != nil {
		return nil, err
	}
	key := make([]byte, 32)
	if _, err := rand.Read(key); err != nil {
		return nil, err
	}
	if err := os.WriteFile(v.keyPath, key, 0o600); err != nil {
		return nil, err
	}
	return key, nil
}

func (v *DevicePasswordVault) saveLocked(payload vaultPayload) error {
	key, err := v.loadOrCreateKeyLocked()
	if err != nil {
		return fmt.Errorf("could not prepare vault key: %w", err)
	}
	blk, err := aes.NewCipher(key)
	if err != nil {
		return err
	}
	gcm, err := cipher.NewGCM(blk)
	if err != nil {
		return err
	}
	plain, err := json.Marshal(payload)
	if err != nil {
		return err
	}
	nonce := make([]byte, gcm.NonceSize())
	if _, err := rand.Read(nonce); err != nil {
		return err
	}
	sealed := gcm.Seal(nonce, nonce, plain, nil)

	tmp := v.encPath + ".tmp"
	if err := os.WriteFile(tmp, sealed, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, v.encPath)
}

func (v *DevicePasswordVault) loadLocked() (vaultPayload, error) {
	enc, err := os.ReadFile(v.encPath)
	if err != nil {
		return vaultPayload{}, err
	}
	key, err := os.ReadFile(v.keyPath)
	if err != nil {
		return vaultPayload{}, err
	}
	if len(key) != 32 {
		return vaultPayload{}, errors.New("invalid vault key size")
	}
	blk, err := aes.NewCipher(key)
	if err != nil {
		return vaultPayload{}, err
	}
	gcm, err := cipher.NewGCM(blk)
	if err != nil {
		return vaultPayload{}, err
	}
	ns := gcm.NonceSize()
	if len(enc) < ns+gcm.Overhead() {
		return vaultPayload{}, errors.New("corrupted vault envelope")
	}
	plain, err := gcm.Open(nil, enc[:ns], enc[ns:], nil)
	if err != nil {
		return vaultPayload{}, err
	}
	var payload vaultPayload
	if err := json.Unmarshal(plain, &payload); err != nil {
		return vaultPayload{}, err
	}
	return payload, nil
}
