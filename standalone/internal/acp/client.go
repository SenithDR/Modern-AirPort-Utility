package acp

import (
	"context"
	"fmt"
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
			body = append(body, EncodeWireElement(k, 0, nil)...)
		}
	}
	pkt := Packet{
		Command:   CmdGetProperty,
		HeaderKey: MakeHeaderKey(password),
		Body:      body,
	}
	if _, err := conn.Write(pkt.Encode()); err != nil {
		return nil, fmt.Errorf("failed to send property request: %w", err)
	}

	reply, err := ReadPacket(conn)
	if err != nil {
		return nil, fmt.Errorf("failed to read property response: %w", err)
	}
	if reply.ErrorCode == ErrWrongPassword {
		return nil, ErrWrongPasswordStatus
	}
	if reply.ErrorCode != 0 {
		return nil, fmt.Errorf("base station returned status %d", reply.ErrorCode)
	}

	elems, _ := DecodeWireElements(reply.Body)
	result := make(map[string]string, len(elems))
	for _, e := range elems {
		result[e.Name] = DecodeValueAsString(e.Name, e.Value)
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
