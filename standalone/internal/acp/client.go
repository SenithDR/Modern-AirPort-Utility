package acp

import (
	"context"
	"encoding/binary"
	"fmt"
	"io"
	"net"
	"time"
)

// Client communicates with AirPort 7.x base stations over TCP port 5009.
type Client struct {
	Timeout time.Duration
}

// NewClient returns a Client with sensible LAN timeouts.
func NewClient() *Client {
	return &Client{Timeout: 6 * time.Second}
}

// ReadProperties connects to host:port using password and reads the requested ACP property tags.
func (c *Client) ReadProperties(ctx context.Context, host string, port uint16, password string, keys []string) (map[string]string, error) {
	if port == 0 {
		port = DefaultPort
	}
	if len(keys) == 0 {
		keys = StandardReadKeys
	}
	dialer := net.Dialer{Timeout: c.Timeout}
	conn, err := dialer.DialContext(ctx, "tcp", net.JoinHostPort(host, fmt.Sprintf("%d", port)))
	if err != nil {
		return nil, fmt.Errorf("could not reach base station: %w", err)
	}
	defer conn.Close()
	_ = conn.SetDeadline(time.Now().Add(c.Timeout))

	var body []byte
	for _, k := range keys {
		if len(k) == 4 {
			// AirPort 7.x getprop requests require a 4-byte zero payload per requested tag.
			body = append(body, EncodeWireElement(k, 0, []byte{0, 0, 0, 0})...)
		}
	}
	pkt := Packet{
		Flags:     4,
		Command:   CmdGetProperty,
		HeaderKey: MakeHeaderKey(password),
		Body:      body,
	}
	if _, err := conn.Write(pkt.Encode()); err != nil {
		return nil, fmt.Errorf("failed to send property request: %w", err)
	}

	hdr := make([]byte, HeaderSize)
	if _, err := io.ReadFull(conn, hdr); err != nil {
		return nil, fmt.Errorf("failed to read property header: %w", err)
	}
	reply, _, err := DecodeHeader(hdr, false)
	if err != nil {
		return nil, fmt.Errorf("invalid property response header: %w", err)
	}
	if reply.ErrorCode == ErrWrongPassword {
		return nil, ErrWrongPasswordStatus
	}
	if reply.ErrorCode != 0 {
		return nil, fmt.Errorf("base station returned status %d", reply.ErrorCode)
	}

	result := make(map[string]string)
	elemHdr := make([]byte, 12)
	for {
		if _, err := io.ReadFull(conn, elemHdr); err != nil {
			break
		}
		nameBytes := elemHdr[0:4]
		flags := binary.BigEndian.Uint32(elemHdr[4:8])
		size := int(binary.BigEndian.Uint32(elemHdr[8:12]))
		if nameBytes[0] == 0 && nameBytes[1] == 0 && nameBytes[2] == 0 && nameBytes[3] == 0 {
			break
		}
		if size < 0 || size > 4*1024*1024 {
			break
		}
		val := make([]byte, size)
		if size > 0 {
			if _, err := io.ReadFull(conn, val); err != nil {
				break
			}
		}
		if (flags & 1) == 0 {
			name := string(nameBytes)
			result[name] = DecodeValueAsString(name, val)
		}
	}
	return result, nil
}

// Reboot sends the acRB reboot command to host:port.
func (c *Client) Reboot(ctx context.Context, host string, port uint16, password string) error {
	if port == 0 {
		port = DefaultPort
	}
	dialer := net.Dialer{Timeout: c.Timeout}
	conn, err := dialer.DialContext(ctx, "tcp", net.JoinHostPort(host, fmt.Sprintf("%d", port)))
	if err != nil {
		return fmt.Errorf("could not reach base station: %w", err)
	}
	defer conn.Close()
	_ = conn.SetDeadline(time.Now().Add(c.Timeout))

	pkt := Packet{
		Command:   CmdSetProperty,
		HeaderKey: MakeHeaderKey(password),
		Body:      EncodeWireElement(KeyReboot, 0, []byte{0, 0, 0, 1}),
	}
	if _, err := conn.Write(pkt.Encode()); err != nil {
		return fmt.Errorf("failed to send restart command: %w", err)
	}
	reply, err := ReadPacket(conn)
	if err != nil {
		return nil
	}
	if reply.ErrorCode == ErrWrongPassword {
		return ErrWrongPasswordStatus
	}
	return nil
}
