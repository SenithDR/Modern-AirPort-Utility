package discovery

import (
	"context"
	"encoding/binary"
	"net"
	"strings"
	"time"
)

// DiscoveredDevice represents an AirPort base station discovered over mDNS or added by IP.
type DiscoveredDevice struct {
	ID              string `json:"id"`
	Name            string `json:"name"`
	Host            string `json:"host"`
	Port            uint16 `json:"port"`
	ModelIdentifier string `json:"modelIdentifier"`
	Source          string `json:"source"` // "mdns" or "manual"
}

// Discover sends a lightweight mDNS PTR query for _airport._tcp.local. and collects responding hosts.
// In bridge-mode containers where multicast is blocked, callers should fall back to known/manual IPs.
func Discover(ctx context.Context, timeout time.Duration) []DiscoveredDevice {
	if timeout <= 0 {
		timeout = 1500 * time.Millisecond
	}
	addr, err := net.ResolveUDPAddr("udp4", "224.0.0.251:5353")
	if err != nil {
		return nil
	}
	conn, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4zero, Port: 0})
	if err != nil {
		return nil
	}
	defer conn.Close()

	query := buildPTRQuery("_airport._tcp.local.")
	_, _ = conn.WriteToUDP(query, addr)

	deadline := time.Now().Add(timeout)
	if d, ok := ctx.Deadline(); ok && d.Before(deadline) {
		deadline = d
	}
	_ = conn.SetReadDeadline(deadline)

	seen := map[string]bool{}
	var results []DiscoveredDevice
	buf := make([]byte, 4096)
	for {
		n, src, err := conn.ReadFromUDP(buf)
		if err != nil {
			break
		}
		if src == nil || src.IP == nil {
			continue
		}
		host := src.IP.String()
		if seen[host] || n < 12 {
			continue
		}
		// Ensure this is a DNS response packet referencing _airport
		if buf[2]&0x80 == 0 || !strings.Contains(strings.ToLower(string(buf[:n])), "airport") {
			continue
		}
		seen[host] = true
		results = append(results, DiscoveredDevice{
			ID:     host,
			Name:   "AirPort Base Station",
			Host:   host,
			Port:   5009,
			Source: "mdns",
		})
	}
	return results
}

func buildPTRQuery(name string) []byte {
	var pkt []byte
	hdr := make([]byte, 12)
	binary.BigEndian.PutUint16(hdr[4:6], 1) // QDCOUNT = 1
	pkt = append(pkt, hdr...)
	for _, label := range strings.Split(strings.TrimSuffix(name, "."), ".") {
		pkt = append(pkt, byte(len(label)))
		pkt = append(pkt, []byte(label)...)
	}
	pkt = append(pkt, 0)
	tail := make([]byte, 4)
	binary.BigEndian.PutUint16(tail[0:2], 12) // QTYPE = PTR
	binary.BigEndian.PutUint16(tail[2:4], 1)  // QCLASS = IN
	pkt = append(pkt, tail...)
	return pkt
}
