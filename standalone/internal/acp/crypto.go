package acp

import "crypto/sha256"

// StaticKey is the 16-byte static key used by AirPort 7.x ACP headers for admin password obfuscation.
var StaticKey = [16]byte{
	0x5B, 0x6F, 0xAF, 0x5D, 0x9D, 0x5B, 0x0E, 0x13,
	0x51, 0xF2, 0xDA, 0x1D, 0xE7, 0xE8, 0xD6, 0x73,
}

// HeaderKeystream returns the 32-byte ACP header keystream: ((i + 0x55) & 0xFF) ^ StaticKey[i % 16].
func HeaderKeystream(length int) []byte {
	out := make([]byte, length)
	for i := 0; i < length; i++ {
		out[i] = byte((i+0x55)&0xFF) ^ StaticKey[i%len(StaticKey)]
	}
	return out
}

// MakeHeaderKey obfuscates the admin password into the 32-byte ACP header key field.
func MakeHeaderKey(password string) [32]byte {
	var padded [32]byte
	copy(padded[:], []byte(password))
	stream := HeaderKeystream(32)
	var out [32]byte
	for i := 0; i < 32; i++ {
		out[i] = stream[i] ^ padded[i]
	}
	return out
}

// DeriveModelKey transforms a firmware base key using the ACP byte-wise XOR offset schedule (i + 0x19).
func DeriveModelKey(baseKey []byte) []byte {
	out := make([]byte, len(baseKey))
	for i, b := range baseKey {
		out[i] = b ^ byte((i+0x19)&0xFF)
	}
	return out
}

// SHA256Bytes returns the raw SHA-256 digest.
func SHA256Bytes(data []byte) [32]byte {
	return sha256.Sum256(data)
}
