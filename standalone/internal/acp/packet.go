package acp

import (
	"encoding/binary"
	"errors"
	"fmt"
	"io"
)

const (
	Magic            = "acpp"
	HeaderSize       = 128
	DefaultVersion   = uint32(0x00030001)
	DefaultPort      = uint16(5009)
	ErrWrongPassword = uint32(0xFFFFFFF0)
)

// Command represents an ACP opcode over TCP port 5009.
type Command uint32

const (
	CmdFlashFirmware Command = 0x10
	CmdGetProperty   Command = 0x14
	CmdSetProperty   Command = 0x15
	CmdRPC           Command = 0x19
	CmdAuth          Command = 0x1A
)

var (
	ErrInvalidMagic        = errors.New("invalid ACP packet magic")
	ErrPacketTooShort      = errors.New("ACP packet too short")
	ErrBodyLengthMismatch  = errors.New("ACP body length mismatch")
	ErrInvalidHeaderSum    = errors.New("invalid ACP header checksum")
	ErrInvalidBodySum      = errors.New("invalid ACP body checksum")
	ErrWrongPasswordStatus = errors.New("incorrect base station password")
)

// Adler32 computes the standard Adler-32 checksum used by ACP headers and firmware images.
func Adler32(data []byte) uint32 {
	const modAdler uint32 = 65521
	var a uint32 = 1
	var b uint32 = 0
	for _, bt := range data {
		a = (a + uint32(bt)) % modAdler
		b = (b + a) % modAdler
	}
	return (b << 16) | a
}

// Packet is a 128-byte big-endian ACP header plus body payload.
type Packet struct {
	Version   uint32
	Flags     uint32
	Unused    uint32
	Command   Command
	ErrorCode uint32
	HeaderKey [32]byte
	Body      []byte
}

// Encode serializes the packet into wire bytes.
func (p Packet) Encode() []byte {
	ver := p.Version
	if ver == 0 {
		ver = DefaultVersion
	}
	header := make([]byte, HeaderSize)
	copy(header[0:4], Magic)
	binary.BigEndian.PutUint32(header[4:8], ver)
	// header[8:12] zeroed during checksum calculation
	binary.BigEndian.PutUint32(header[12:16], Adler32(p.Body))
	binary.BigEndian.PutUint32(header[16:20], uint32(len(p.Body)))
	binary.BigEndian.PutUint32(header[20:24], p.Flags)
	binary.BigEndian.PutUint32(header[24:28], p.Unused)
	binary.BigEndian.PutUint32(header[28:32], uint32(p.Command))
	binary.BigEndian.PutUint32(header[32:36], p.ErrorCode)
	copy(header[48:80], p.HeaderKey[:])

	binary.BigEndian.PutUint32(header[8:12], Adler32(header))

	out := make([]byte, HeaderSize+len(p.Body))
	copy(out, header)
	copy(out[HeaderSize:], p.Body)
	return out
}

// DecodeHeader validates and parses a 128-byte ACP header.
func DecodeHeader(data []byte, validateChecksum bool) (Packet, int, error) {
	if len(data) < HeaderSize {
		return Packet{}, 0, ErrPacketTooShort
	}
	hdr := data[:HeaderSize]
	if string(hdr[0:4]) != Magic {
		return Packet{}, 0, ErrInvalidMagic
	}
	if validateChecksum {
		stored := binary.BigEndian.Uint32(hdr[8:12])
		zeroed := make([]byte, HeaderSize)
		copy(zeroed, hdr)
		zeroed[8], zeroed[9], zeroed[10], zeroed[11] = 0, 0, 0, 0
		if Adler32(zeroed) != stored {
			return Packet{}, 0, ErrInvalidHeaderSum
		}
	}
	var key [32]byte
	copy(key[:], hdr[48:80])
	pkt := Packet{
		Version:   binary.BigEndian.Uint32(hdr[4:8]),
		Flags:     binary.BigEndian.Uint32(hdr[20:24]),
		Unused:    binary.BigEndian.Uint32(hdr[24:28]),
		Command:   Command(binary.BigEndian.Uint32(hdr[28:32])),
		ErrorCode: binary.BigEndian.Uint32(hdr[32:36]),
		HeaderKey: key,
	}
	bodySize := int(binary.BigEndian.Uint32(hdr[16:20]))
	return pkt, bodySize, nil
}

// Decode validates and parses a complete ACP packet (header + body).
func Decode(data []byte) (Packet, error) {
	pkt, bodySize, err := DecodeHeader(data, true)
	if err != nil {
		return Packet{}, err
	}
	if len(data) != HeaderSize+bodySize {
		return Packet{}, fmt.Errorf("%w: got %d, expected %d", ErrBodyLengthMismatch, len(data)-HeaderSize, bodySize)
	}
	body := make([]byte, bodySize)
	copy(body, data[HeaderSize:])
	storedBodySum := binary.BigEndian.Uint32(data[12:16])
	if Adler32(body) != storedBodySum {
		return Packet{}, ErrInvalidBodySum
	}
	pkt.Body = body
	return pkt, nil
}

// ReadPacket reads a single ACP packet from r.
func ReadPacket(r io.Reader) (Packet, error) {
	hdr := make([]byte, HeaderSize)
	if _, err := io.ReadFull(r, hdr); err != nil {
		return Packet{}, err
	}
	pkt, bodySize, err := DecodeHeader(hdr, false)
	if err != nil {
		return Packet{}, err
	}
	if bodySize > 0 {
		body := make([]byte, bodySize)
		if _, err := io.ReadFull(r, body); err != nil {
			return Packet{}, err
		}
		pkt.Body = body
	}
	return pkt, nil
}
