package acp

// PropertyMetadata provides human-readable labels, descriptions, and types for ACP property keys.
type PropertyMetadata struct {
	Key         string
	Label       string
	Description string
	TypeName    string
}

var propertyCatalog = map[string]PropertyMetadata{
	// Base Station identity & system
	"syNm": {Key: "syNm", Label: "Base Station Name", Description: "Friendly name shown for this AirPort device on your network.", TypeName: "String"},
	"syPW": {Key: "syPW", Label: "Base Station Password", Description: "Administrator password required to configure this base station.", TypeName: "Secret"},
	"syVs": {Key: "syVs", Label: "Firmware Version", Description: "Installed AirPort firmware software version.", TypeName: "String"},
	"syAP": {Key: "syAP", Label: "Model Code", Description: "Numeric Apple AirPort hardware identifier (115 for AirPort Express A1392).", TypeName: "UInt32"},
	"waMA": {Key: "waMA", Label: "WAN MAC Address", Description: "Hardware Ethernet address of the primary WAN network interface.", TypeName: "MAC"},
	"syUT": {Key: "syUT", Label: "Uptime", Description: "Seconds elapsed since the base station last restarted.", TypeName: "UInt32"},
	"acRB": {Key: "acRB", Label: "Restart Command", Description: "Triggers a soft restart of the base station.", TypeName: "Command"},
	"raWB": {Key: "raWB", Label: "Allow Setup Over WAN", Description: "Allows remote administration over the Ethernet WAN port.", TypeName: "Bool"},
	"syWA": {Key: "syWA", Label: "Allow Setup Over WAN", Description: "Legacy flag controlling remote administration over the WAN port.", TypeName: "Bool"},
	"timz": {Key: "timz", Label: "Time Zone", Description: "IANA time zone identifier used for device clocks and logs.", TypeName: "String"},
	"syTZ": {Key: "syTZ", Label: "Time Zone", Description: "Legacy time zone identifier used for device clocks and logs.", TypeName: "String"},
	"ntSV": {Key: "ntSV", Label: "NTP Time Server", Description: "Network time server hostname used to keep the clock accurate.", TypeName: "String"},
	"syNT": {Key: "syNT", Label: "NTP Time Server", Description: "Legacy network time server hostname.", TypeName: "String"},
	"syDG": {Key: "syDG", Label: "Diagnostics and Usage", Description: "Controls whether diagnostic and usage logs are saved on the device.", TypeName: "Bool"},
	"Prof": {Key: "Prof", Label: "Device Profile Container", Description: "Full binary CFB0 configuration profile returned by AirPort 7.x firmware.", TypeName: "Binary"},

	// AirPlay / AirPlay 2
	"auRR": {Key: "auRR", Label: "AirPlay Enabled", Description: "Enables or disables AirPlay and AirPlay 2 audio streaming on this device.", TypeName: "Bool"},
	"auNN": {Key: "auNN", Label: "AirPlay Speaker Name", Description: "Speaker name advertised in the AirPlay output menu on Macs, iPhones, and iPads.", TypeName: "String"},
	"auNP": {Key: "auNP", Label: "AirPlay Speaker Password", Description: "Optional password required before devices can stream audio to this speaker.", TypeName: "Secret"},
	"aWan": {Key: "aWan", Label: "AirPlay Over WAN", Description: "Allows AirPlay audio traffic over the WAN port when enabled.", TypeName: "Bool"},
	"hkSt": {Key: "hkSt", Label: "HomeKit Managed", Description: "Indicates whether Apple Home manages AirPlay access restrictions for this device.", TypeName: "Bool"},

	// Wireless
	"wiMd": {Key: "wiMd", Label: "Wireless Network Mode", Description: "Operating mode for the Wi-Fi radio (Off, Create, Join, or Extend).", TypeName: "UInt32"},
	"wiSS": {Key: "wiSS", Label: "Wireless Network Name", Description: "Primary Wi-Fi network name (SSID).", TypeName: "String"},
	"wiSc": {Key: "wiSc", Label: "Wireless Security", Description: "Encryption standard used to protect the Wi-Fi network.", TypeName: "String"},
	"wiPW": {Key: "wiPW", Label: "Wireless Password", Description: "Passphrase required to join the Wi-Fi network.", TypeName: "Secret"},
	"wi5N": {Key: "wi5N", Label: "5 GHz Network Name", Description: "Optional separate SSID for the 5 GHz wireless band.", TypeName: "String"},
	"wiGE": {Key: "wiGE", Label: "Guest Network Enabled", Description: "Enables or disables the isolated guest Wi-Fi network.", TypeName: "Bool"},
	"wiGS": {Key: "wiGS", Label: "Guest Network Name", Description: "Network name (SSID) broadcast for the guest Wi-Fi network.", TypeName: "String"},
	"wiCC": {Key: "wiCC", Label: "Wireless Country Code", Description: "Regulatory country code determining permitted Wi-Fi channels and power.", TypeName: "String"},
	"wiC2": {Key: "wiC2", Label: "2.4 GHz Channel", Description: "Fixed channel used by the 2.4 GHz radio, or automatic when unset.", TypeName: "UInt32"},
	"wiC5": {Key: "wiC5", Label: "5 GHz Channel", Description: "Fixed channel used by the 5 GHz radio, or automatic when unset.", TypeName: "UInt32"},
	"wiHd": {Key: "wiHd", Label: "Hidden Network", Description: "Suppresses broadcasting the Wi-Fi network name in beacon frames.", TypeName: "Bool"},

	// Internet & WAN
	"inMd": {Key: "inMd", Label: "Internet Connection Method", Description: "How the base station obtains its IP address (DHCP, Static IP, or PPPoE).", TypeName: "String"},
	"inIP": {Key: "inIP", Label: "IPv4 Address", Description: "Current IPv4 address assigned to the base station.", TypeName: "IPv4"},
	"inSM": {Key: "inSM", Label: "Subnet Mask", Description: "IPv4 subnet mask defining the local network size.", TypeName: "IPv4"},
	"inGW": {Key: "inGW", Label: "Router Address", Description: "Default gateway IPv4 address for outbound traffic.", TypeName: "IPv4"},
	"inDN": {Key: "inDN", Label: "DNS Servers", Description: "Domain Name System servers used to resolve hostnames.", TypeName: "String"},
	"inDM": {Key: "inDM", Label: "Domain Name", Description: "Optional local DNS search domain suffix.", TypeName: "String"},
	"inV6": {Key: "inV6", Label: "IPv6 Mode", Description: "IPv6 configuration mode (Automatically, Manually, or Link-Local Only).", TypeName: "String"},
	"waCV": {Key: "waCV", Label: "WAN Config Mode", Description: "Firmware code indicating DHCP, Static IP, or PPPoE WAN configuration.", TypeName: "UInt32"},
	"waIP": {Key: "waIP", Label: "WAN IPv4 Address", Description: "IPv4 address currently assigned to the WAN interface.", TypeName: "IPv4"},
	"waSM": {Key: "waSM", Label: "WAN Subnet Mask", Description: "Subnet mask currently applied to the WAN interface.", TypeName: "IPv4"},
	"waRA": {Key: "waRA", Label: "WAN Router Address", Description: "Gateway IPv4 address learned or configured on the WAN interface.", TypeName: "IPv4"},
	"waD1": {Key: "waD1", Label: "Primary DNS Server", Description: "First DNS server IPv4 address configured on the WAN interface.", TypeName: "IPv4"},
	"waD2": {Key: "waD2", Label: "Secondary DNS Server", Description: "Second DNS server IPv4 address configured on the WAN interface.", TypeName: "IPv4"},
	"waDN": {Key: "waDN", Label: "WAN Domain Name", Description: "Domain name suffix learned or configured on the WAN interface.", TypeName: "String"},
	"laIP": {Key: "laIP", Label: "LAN IPv4 Address", Description: "Internal LAN IPv4 address used by the base station.", TypeName: "IPv4"},

	// Network & DHCP
	"ntMd": {Key: "ntMd", Label: "Router Mode", Description: "Controls routing and DHCP behavior (Off/Bridge Mode, DHCP Only, or DHCP and NAT).", TypeName: "UInt32"},
	"bsRM": {Key: "bsRM", Label: "Firmware Router Mode", Description: "Raw firmware router mode selector.", TypeName: "UInt32"},
	"dhSt": {Key: "dhSt", Label: "DHCP Range Start", Description: "First IPv4 address handed out by the built-in DHCP server.", TypeName: "IPv4"},
	"dhBg": {Key: "dhBg", Label: "DHCP Range Start", Description: "Firmware starting IPv4 address for the DHCP address pool.", TypeName: "IPv4"},
	"dhEn": {Key: "dhEn", Label: "DHCP Range End", Description: "Last IPv4 address handed out by the built-in DHCP server.", TypeName: "IPv4"},
	"dhLs": {Key: "dhLs", Label: "DHCP Lease Duration", Description: "How long DHCP address leases remain valid (in minutes).", TypeName: "UInt32"},
	"dhLe": {Key: "dhLe", Label: "DHCP Lease Seconds", Description: "Raw DHCP lease duration reported by firmware (in seconds).", TypeName: "UInt32"},
	"ntNP": {Key: "ntNP", Label: "NAT Port Mapping Protocol", Description: "Allows local apps to request temporary port forwarding via NAT-PMP.", TypeName: "Bool"},
	"naFl": {Key: "naFl", Label: "NAT Flags", Description: "Firmware flag controlling NAT Port Mapping Protocol (NAT-PMP).", TypeName: "Bool"},
	"ntIG": {Key: "ntIG", Label: "IGMP Snooping", Description: "Optimizes multicast traffic delivery across local network ports.", TypeName: "Bool"},

	// Auxiliary hardware
	"prEn": {Key: "prEn", Label: "Printer Sharing", Description: "Shares a USB printer connected to the AirPort Express.", TypeName: "Bool"},
	"prNm": {Key: "prNm", Label: "Shared Printer Name", Description: "Name advertised on the network for a shared USB printer.", TypeName: "String"},
	"wpEn": {Key: "wpEn", Label: "WPS Enabled", Description: "Enables Wi-Fi Protected Setup push-button/PIN pairing.", TypeName: "Bool"},
	"dkEn": {Key: "dkEn", Label: "Disk Sharing", Description: "Enables network sharing for attached storage devices.", TypeName: "Bool"},

	// Advanced options
	"snEn": {Key: "snEn", Label: "SNMP Monitoring", Description: "Enables read-only SNMP telemetry queries from local network monitors.", TypeName: "Bool"},
	"snAF": {Key: "snAF", Label: "SNMP Access Flags", Description: "Bitmask controlling SNMP availability (bit 1 disables, bit 0 blocks WAN).", TypeName: "UInt32"},
	"syPR": {Key: "syPR", Label: "SNMP Community String", Description: "Shared secret required for SNMP monitoring queries.", TypeName: "Secret"},
	"snWA": {Key: "snWA", Label: "SNMP Over WAN", Description: "Permits SNMP queries arriving via the WAN port.", TypeName: "Bool"},
	"lgEn": {Key: "lgEn", Label: "Remote Syslog", Description: "Forwards device diagnostic logs to a remote syslog server.", TypeName: "Bool"},
	"lgSv": {Key: "lgSv", Label: "Syslog Server", Description: "Hostname or IP address receiving remote syslog messages.", TypeName: "String"},
	"slCl": {Key: "slCl", Label: "Syslog Destination IP", Description: "Firmware IPv4 address for forwarding remote syslog messages.", TypeName: "IPv4"},
	"slvl": {Key: "slvl", Label: "Syslog Level", Description: "Minimum severity threshold (0 Emergency through 7 Debug) for logging.", TypeName: "UInt32"},
	"lgPt": {Key: "lgPt", Label: "Syslog Port", Description: "UDP port used when sending remote syslog messages.", TypeName: "UInt32"},
	"LEDc": {Key: "LEDc", Label: "Status LED Mode", Description: "Controls the front status indicator light (Off, Standard, or Flash).", TypeName: "UInt32"},
	"leMd": {Key: "leMd", Label: "Status LED Mode", Description: "Legacy front status indicator light mode.", TypeName: "UInt32"},
	"txPw": {Key: "txPw", Label: "Transmit Power", Description: "Wi-Fi radio transmit power percentage (10% to 100%).", TypeName: "UInt32"},
	"mcRt": {Key: "mcRt", Label: "Multicast Rate", Description: "Minimum wireless data rate for multicast traffic (in Mbps).", TypeName: "UInt32"},
	"irEn": {Key: "irEn", Label: "Interference Robustness", Description: "Adjusts radio thresholds to reduce interference from nearby electronics.", TypeName: "Bool"},
	"etSD": {Key: "etSD", Label: "Ethernet Speed / Duplex", Description: "Link speed and duplex negotiation mode for the Ethernet port.", TypeName: "String"},
	"stRt": {Key: "stRt", Label: "Static Routes", Description: "Custom static IPv4 routing table entries.", TypeName: "String"},
}

// LookupProperty returns metadata for key, falling back to a safe generic entry.
func LookupProperty(key string) PropertyMetadata {
	if meta, ok := propertyCatalog[key]; ok {
		return meta
	}
	return PropertyMetadata{
		Key:         key,
		Label:       key,
		Description: "Raw AirPort configuration property.",
		TypeName:    "Value",
	}
}
