package crypto

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/hex"
	"errors"
	"fmt"

	"golang.org/x/crypto/scrypt"
)

const (
	MinPasswordLength = 8
	scryptN           = 32768
	scryptR           = 8
	scryptP           = 1
	scryptKeyLen      = 32
	saltLen           = 32
)

// HashPassword generates a 32-byte random salt and derives an scrypt hash (both hex-encoded).
func HashPassword(password string) (hashHex string, saltHex string, err error) {
	if len(password) < MinPasswordLength {
		return "", "", fmt.Errorf("password must be at least %d characters", MinPasswordLength)
	}
	salt := make([]byte, saltLen)
	if _, err := rand.Read(salt); err != nil {
		return "", "", fmt.Errorf("could not generate password salt: %w", err)
	}
	derived, err := scrypt.Key([]byte(password), salt, scryptN, scryptR, scryptP, scryptKeyLen)
	if err != nil {
		return "", "", fmt.Errorf("could not derive password hash: %w", err)
	}
	return hex.EncodeToString(derived), hex.EncodeToString(salt), nil
}

// VerifyPassword compares a candidate password against stored hex hash and salt in constant time.
func VerifyPassword(password string, hashHex string, saltHex string) bool {
	if password == "" || hashHex == "" || saltHex == "" {
		return false
	}
	expected, err := hex.DecodeString(hashHex)
	if err != nil || len(expected) != scryptKeyLen {
		return false
	}
	salt, err := hex.DecodeString(saltHex)
	if err != nil || len(salt) != saltLen {
		return false
	}
	candidate, err := scrypt.Key([]byte(password), salt, scryptN, scryptR, scryptP, scryptKeyLen)
	if err != nil {
		return false
	}
	return subtle.ConstantTimeCompare(candidate, expected) == 1
}

// ValidatePasswordPair validates non-empty length >= MinPasswordLength and confirmation match.
func ValidatePasswordPair(password string, confirm string) error {
	if password == "" {
		return errors.New("password cannot be empty")
	}
	if len(password) < MinPasswordLength {
		return fmt.Errorf("password must be at least %d characters", MinPasswordLength)
	}
	if password != confirm {
		return errors.New("passwords do not match")
	}
	return nil
}
