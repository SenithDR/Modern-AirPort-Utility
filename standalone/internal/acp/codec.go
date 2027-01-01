package acp

import (
	"encoding/binary"
	"fmt"
	"net"
	"strings"
)

// Known 4-character ACP property tags used across AirPort 7.x base stations.
const (
	KeyBaseStationName    = "syNm"
	KeyFirmwareVersion    = "syVs"
	KeyModelCode          = "syAP"
	KeyWANMAC             = "waMA"
	KeyUptime             = "syUT"
	KeyReboot             = "acRB"
	KeyAllowSetupOverWAN  = "raWB"
	KeyTimeZone           = "timz"
	KeyNTPServer          = "ntSV"
	KeyProfileBlob        = "Prof"
	KeyAirPlayEnabled     = "auRR"
	KeyAirPlaySpeakerName = "auNN"
	KeyAirPlayPassword    = "auNP"
	KeyAirPlayOverWAN     = "aWan"
	KeyHomeKitManaged     = "hkSt"
	KeyWirelessMode       = "wiMd"
	KeyWirelessSSID       = "wiSS"
	KeyWirelessSecurity   = "wiSc"
	KeyWirelessPassphrase = "wiPW"
	KeyWirelessGuestEn    = "wiGE"
	KeyWirelessGuestSSID  = "wiGS"
	KeyWirelessCountry    = "wiCC"
	KeyWirelessHidden     = "wiHd"
	KeyRouterMode         = "bsRM"
	KeyWANConfigValue     = "waCV"
	KeyWANIPv4            = "waIP"
	KeyWANSubnet          = "waSM"
	KeyWANRouter          = "waRA"
	KeyWANDNS1            = "waD1"
	KeyWANDNS2            = "waD2"
	KeyWANDomainName      = "waDN"
	KeyLANIPv4            = "laIP"
	KeyDHCPBegin          = "dhBg"
	KeyDHCPEnd            = "dhEn"
	KeyDHCPLeaseSeconds   = "dhLe"
	KeySNMPAccessFlags    = "snAF"
	KeySNMPCommunity      = "syPR"
	KeySyslogClientIP     = "slCl"
	KeySyslogLevel        = "slvl"
	KeyStatusLEDMode      = "LEDc"
	KeyTransmitPower      = "txPw"
	KeyMulticastRate      = "mcRt"
	KeyInterferenceRobust = "irEn"
)

// SensitiveKeys must always be masked in UI diffs, inspectors, and logs.
var SensitiveKeys = map[string]bool{
	"syPW": true,
	"auNP": true,
	"wiPW": true,
	"syPR": true,
}

// IPv4WireKeys are encoded as 4-byte packed IPv4 addresses on AirPort 7.x firmware.
var IPv4WireKeys = map[string]bool{
	"waIP": true, "waSM": true, "waRA": true,
	"waD1": true, "waD2": true,
	"dhBg": true, "dhEn": true,
	"laIP": true, "slCl": true,
}

// StandardReadKeys lists the properties queried during AirPort Express inspection.
var StandardReadKeys = []string{
	KeyBaseStationName, KeyModelCode, KeyFirmwareVersion, KeyWANMAC, KeyUptime, KeyStatusLEDMode,
	KeyAirPlayEnabled, KeyAirPlaySpeakerName, KeyAirPlayPassword, KeyAirPlayOverWAN, KeyHomeKitManaged,
	KeyAllowSetupOverWAN, KeyNTPServer,
	KeyWANConfigValue, KeyWANIPv4, KeyWANSubnet, KeyWANRouter, KeyWANDNS1, KeyWANDNS2, KeyWANDomainName,
	KeyRouterMode, KeyDHCPBegin, KeyDHCPEnd, KeyDHCPLeaseSeconds,
	KeySNMPAccessFlags, KeySNMPCommunity, KeySyslogClientIP, KeySyslogLevel,
	KeyProfileBlob,
}

// WireElement is a single 4-byte tag + flags + byte payload returned in an ACP stream.
type WireElement struct {
	Name  string
	Flags uint32
	Value []byte
}

// EncodeWireElement encodes a 4-character ACP tag, flags, and payload.
func EncodeWireElement(name string, flags uint32, value []byte) []byte {
	out := make([]byte, 12+len(value))
	copy(out[0:4], []byte(name))
	binary.BigEndian.PutUint32(out[4:8], flags)
	binary.BigEndian.PutUint32(out[8:12], uint32(len(value)))
	copy(out[12:], value)
	return out
}

// DecodeWireElements parses a sequence of ACP wire elements from a packet body.
func DecodeWireElements(body []byte) ([]WireElement, error) {
	var out []WireElement
	pos := 0
	for pos+12 <= len(body) {
		name := string(body[pos : pos+4])
		flags := binary.BigEndian.Uint32(body[pos+4 : pos+8])
		size := int(binary.BigEndian.Uint32(body[pos+8 : pos+12]))
		pos += 12
		if size < 0 || pos+size > len(body) {
			return out, fmt.Errorf("truncated ACP element %q", name)
		}
		val := make([]byte, size)
		copy(val, body[pos:pos+size])
		out = append(out, WireElement{Name: name, Flags: flags, Value: val})
		pos += size
	}
	return out, nil
}

// DecodeValueAsString renders a raw ACP property byte slice cleanly for UI inspection.
func DecodeValueAsString(key string, raw []byte) string {
	if SensitiveKeys[key] {
		if len(raw) == 0 {
			return ""
		}
		return "********"
	}
	if IPv4WireKeys[key] && len(raw) == 4 {
		return net.IPv4(raw[0], raw[1], raw[2], raw[3]).String()
	}
	if key == KeyWANMAC && len(raw) == 6 {
		return fmt.Sprintf("%02X:%02X:%02X:%02X:%02X:%02X", raw[0], raw[1], raw[2], raw[3], raw[4], raw[5])
	}
	if len(raw) == 4 && (key == KeyUptime || key == KeyRouterMode || key == KeyDHCPLeaseSeconds || key == KeySNMPAccessFlags || key == KeySyslogLevel || key == KeyStatusLEDMode) {
		return fmt.Sprintf("%d", binary.BigEndian.Uint32(raw))
	}
	if len(raw) == 1 && (key == KeyAirPlayEnabled || key == KeyAirPlayOverWAN || key == KeyHomeKitManaged || key == KeyAllowSetupOverWAN) {
		if raw[0] != 0 {
			return "Enabled"
		}
		return "Disabled"
	}
	trimmed := strings.TrimRight(string(raw), "\x00")
	printable := true
	for _, r := range trimmed {
		if r < 0x20 || r == 0x7F {
			printable = false
			break
		}
	}
	if printable && len(trimmed) > 0 {
		return trimmed
	}
	return fmt.Sprintf("%d bytes", len(raw))
}

// ModelDisplayName maps AirPort model identifiers to friendly product names.
func ModelDisplayName(modelID string) string {
	switch modelID {
	case "AirPort10,115", "115":
		return "AirPort Express (2nd Generation, A1392)"
	case "AirPort4,107", "107":
		return "AirPort Express (1st Generation)"
	case "AirPort10,120", "120":
		return "AirPort Extreme (6th Generation)"
	case "AirPort10,119", "119":
		return "AirPort Time Capsule (5th Generation)"
	default:
		if modelID == "" {
			return "AirPort Base Station"
		}
		return "AirPort (" + modelID + ")"
	}
}
