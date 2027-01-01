package acp

import (
	"bytes"
	"testing"
)

func TestPacketEncodeDecodeRoundTrip(t *testing.T) {
	body := EncodeWireElement(KeyBaseStationName, 0, []byte("Test"))
	pkt := Packet{
		Command:   CmdGetProperty,
		HeaderKey: MakeHeaderKey("demo-pass"),
		Body:      body,
	}
	encoded := pkt.Encode()
	decoded, err := Decode(encoded)
	if err != nil {
		t.Fatalf("Decode failed: %v", err)
	}
	if decoded.Command != CmdGetProperty || !bytes.Equal(decoded.Body, body) {
		t.Fatalf("decoded packet mismatch: %+v", decoded)
	}
	elems, err := DecodeWireElements(decoded.Body)
	if err != nil || len(elems) != 1 || elems[0].Name != KeyBaseStationName {
		t.Fatalf("unexpected wire elements: %+v err=%v", elems, err)
	}
}

func TestStreamCipherRoundTrip(t *testing.T) {
	key := []byte("0123456789abcdef")
	iv := []byte("abcdef0123456789")
	enc, err := NewStreamCipher(key, iv)
	if err != nil {
		t.Fatalf("NewStreamCipher failed: %v", err)
	}
	dec, _ := NewStreamCipher(key, iv)
	plain := []byte("AirPort Express ACP payload test")
	cipherText, err := enc.Crypt(plain)
	if err != nil {
		t.Fatalf("Crypt encrypt failed: %v", err)
	}
	recovered, err := dec.Crypt(cipherText)
	if err != nil || !bytes.Equal(recovered, plain) {
		t.Fatalf("Crypt decrypt mismatch: %q vs %q", recovered, plain)
	}
}

func TestAdler32KnownValue(t *testing.T) {
	// Standard RFC 1950 test vector: Adler32("Wikipedia") = 0x11E60398
	got := Adler32([]byte("Wikipedia"))
	if got != 0x11E60398 {
		t.Fatalf("expected 0x11E60398, got 0x%08X", got)
	}
}

func TestDecode7xModelCodeAndBoolFlags(t *testing.T) {
	if got := DecodeValueAsString(KeyModelCode, []byte{0, 0, 0, 115}); got != "115" {
		t.Fatalf("expected syAP=115, got %q", got)
	}
	if got := DecodeValueAsString(KeyAirPlayEnabled, []byte{0, 1}); got != "Enabled" {
		t.Fatalf("expected 2-byte auRR=Enabled, got %q", got)
	}
	if got := DecodeValueAsString(KeyAirPlayEnabled, []byte{0, 0}); got != "Disabled" {
		t.Fatalf("expected 2-byte auRR=Disabled, got %q", got)
	}
	meta := LookupProperty(KeyAirPlayEnabled)
	if meta.Label != "AirPlay Enabled" || meta.Description == "" {
		t.Fatalf("unexpected metadata for auRR: %+v", meta)
	}
}
