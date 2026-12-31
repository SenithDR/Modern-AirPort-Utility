import Foundation

/// Known 4-character ACP property tags used across AirPort 7.x base stations.
public enum ACPPropertyKey {
    // Base Station identity & system
    public static let baseStationName = "syNm"
    public static let baseStationPassword = "syPW"
    public static let firmwareVersion = "syVs"
    public static let modelCode = "syAP"
    public static let wanMAC = "waMA"
    public static let uptime = "syUT"
    public static let reboot = "acRB"
    public static let allowSetupOverWAN = "raWB"
    public static let legacyAllowSetupOverWAN = "syWA"
    public static let timeZone = "timz"
    public static let legacyTimeZone = "syTZ"
    public static let ntpServer = "ntSV"
    public static let legacyNtpServer = "syNT"
    public static let diagnosticsEnabled = "syDG"
    public static let profileBlob = "Prof"

    // AirPlay / AirPlay 2
    public static let airPlayEnabled = "auRR"
    public static let airPlaySpeakerName = "auNN"
    public static let airPlayPassword = "auNP"
    public static let airPlayOverWAN = "aWan"
    public static let homeKitManaged = "hkSt"

    // Wireless
    public static let wirelessMode = "wiMd"
    public static let wirelessSSID = "wiSS"
    public static let wirelessSecurity = "wiSc"
    public static let wirelessPassphrase = "wiPW"
    public static let wireless5GHzName = "wi5N"
    public static let wirelessGuestEnabled = "wiGE"
    public static let wirelessGuestSSID = "wiGS"
    public static let wirelessCountry = "wiCC"
    public static let wirelessChannel24 = "wiC2"
    public static let wirelessChannel5 = "wiC5"
    public static let wirelessHidden = "wiHd"

    // Internet & Network (canonical internal + 7.8.1 wire keys)
    public static let internetMode = "inMd"
    public static let ipv4Address = "inIP"
    public static let subnetMask = "inSM"
    public static let routerAddress = "inGW"
    public static let dnsServers = "inDN"
    public static let domainName = "inDM"
    public static let ipv6Mode = "inV6"
    public static let routerMode = "ntMd"
    public static let dhcpStart = "dhSt"
    public static let dhcpEnd = "dhEn"
    public static let dhcpLeaseMinutes = "dhLs"
    public static let natPMPEnabled = "ntNP"
    public static let igmpSnoopingEnabled = "ntIG"

    // 7.8.1 direct wire keys
    public static let wanConfigValue = "waCV"
    public static let wanIPv4Address = "waIP"
    public static let wanSubnetMask = "waSM"
    public static let wanRouterAddress = "waRA"
    public static let wanDNS1 = "waD1"
    public static let wanDNS2 = "waD2"
    public static let wanDomainName = "waDN"
    public static let lanIPv4Address = "laIP"
    public static let baseStationRouterMode = "bsRM"
    public static let dhcpRangeBegin = "dhBg"
    public static let dhcpRangeEnd = "dhEn"
    public static let dhcpLeaseSeconds = "dhLe"
    public static let natFlags = "naFl"

    // Auxiliary hardware
    public static let printerSharingEnabled = "prEn"
    public static let printerName = "prNm"
    public static let wpsEnabled = "wpEn"
    public static let diskSharingEnabled = "dkEn"

    // Advanced Options (beyond modern AirPort Utility)
    public static let snmpEnabled = "snEn"
    public static let snmpAccessFlags = "snAF"
    public static let snmpCommunity = "syPR"
    public static let snmpOverWAN = "snWA"
    public static let syslogEnabled = "lgEn"
    public static let syslogServer = "lgSv"
    public static let syslogClientIP = "slCl"
    public static let syslogLevel = "slvl"
    public static let syslogPort = "lgPt"
    public static let statusLEDMode = "LEDc"
    public static let legacyStatusLEDMode = "leMd"
    public static let transmitPower = "txPw"
    public static let multicastRate = "mcRt"
    public static let interferenceRobustness = "irEn"
    public static let ethernetSpeedDuplex = "etSD"
    public static let staticRoutes = "stRt"

    /// 4-byte packed IPv4 wire tags on AirPort 7.x firmware.
    public static let ipv4WireKeys: Set<String> = [
        wanIPv4Address, wanSubnetMask, wanRouterAddress,
        wanDNS1, wanDNS2,
        dhcpRangeBegin, dhcpRangeEnd,
        lanIPv4Address, syslogClientIP
    ]

    /// Keys that hold secrets and MUST always be masked in diffs, inspectors, and logs.
    public static let sensitiveKeys: Set<String> = [
        baseStationPassword,
        airPlayPassword,
        wirelessPassphrase,
        snmpCommunity
    ]

    /// Standard read-only property list queried during AirPort Express inspection.
    public static let standardReadKeys: [String] = [
        baseStationName, modelCode, firmwareVersion, wanMAC, uptime, statusLEDMode,
        airPlayEnabled, airPlaySpeakerName, airPlayPassword, airPlayOverWAN, homeKitManaged,
        allowSetupOverWAN, ntpServer,
        wanConfigValue, wanIPv4Address, wanSubnetMask, wanRouterAddress, wanDNS1, wanDNS2, wanDomainName,
        baseStationRouterMode, dhcpRangeBegin, dhcpRangeEnd, dhcpLeaseSeconds, natFlags,
        snmpAccessFlags, snmpCommunity, syslogClientIP, syslogLevel,
        profileBlob
    ]
}

public enum ACPPropertyValue: Sendable, Equatable {
    case string(String)
    case int32(Int32)
    case uint32(UInt32)
    case bool(Bool)
    case data(Data)

    var typeTag: UInt8 {
        switch self {
        case .string: return 1
        case .int32: return 2
        case .uint32: return 3
        case .bool: return 4
        case .data: return 5
        }
    }

    public var displayString: String {
        switch self {
        case .string(let s): return s
        case .int32(let i): return String(i)
        case .uint32(let u): return String(u)
        case .bool(let b): return b ? "Enabled" : "Disabled"
        case .data(let d): return "\(d.count) bytes"
        }
    }

    /// Encodes a property value into raw ACP wire bytes for `setprop`.
    public func toWireBytes() -> Data {
        toWireBytes(forKey: "")
    }

    /// Encodes a property value using key-specific AirPort 7.x wire formats.
    public func toWireBytes(forKey key: String) -> Data {
        switch self {
        case .string(let s):
            if ACPPropertyKey.ipv4WireKeys.contains(key) {
                let parts = s.split(separator: ".", omittingEmptySubsequences: false)
                if parts.count == 4 {
                    let octets = parts.compactMap { UInt8($0) }
                    if octets.count == 4 {
                        return Data(octets)
                    }
                }
            }
            return Data(s.utf8)
        case .int32(let i):
            var be = i.bigEndian
            return withUnsafeBytes(of: &be) { Data($0) }
        case .uint32(let u):
            var be = u.bigEndian
            return withUnsafeBytes(of: &be) { Data($0) }
        case .bool(let b):
            if key == ACPPropertyKey.airPlayEnabled {
                return Data([0x00, b ? 0x01 : 0x00])
            }
            if key == ACPPropertyKey.natFlags || key == ACPPropertyKey.natPMPEnabled {
                var be = UInt32(b ? 1 : 0).bigEndian
                return withUnsafeBytes(of: &be) { Data($0) }
            }
            return Data([b ? 0x01 : 0x00])
        case .data(let d):
            return d
        }
    }

    /// Decodes raw ACP wire bytes into a typed `ACPPropertyValue` based on the 4-char key.
    public static func fromWireBytes(_ data: Data, forKey key: String) -> ACPPropertyValue {
        let bytes = Array(data)

        if key == ACPPropertyKey.profileBlob {
            return .data(Data(bytes))
        }

        if ACPPropertyKey.ipv4WireKeys.contains(key) && bytes.count == 4 {
            let isPrintableASCII = bytes.allSatisfy { (0x20...0x7E).contains($0) }
            if !isPrintableASCII || bytes.contains(where: { $0 == 0 }) {
                return .string("\(bytes[0]).\(bytes[1]).\(bytes[2]).\(bytes[3])")
            }
        }

        switch key {
        case ACPPropertyKey.modelCode, ACPPropertyKey.uptime, ACPPropertyKey.wirelessMode,
             ACPPropertyKey.routerMode, ACPPropertyKey.baseStationRouterMode,
             ACPPropertyKey.statusLEDMode, ACPPropertyKey.legacyStatusLEDMode,
             ACPPropertyKey.transmitPower, ACPPropertyKey.syslogPort, ACPPropertyKey.syslogLevel,
             ACPPropertyKey.snmpAccessFlags, ACPPropertyKey.multicastRate,
             ACPPropertyKey.dhcpLeaseMinutes, ACPPropertyKey.dhcpLeaseSeconds,
             ACPPropertyKey.wanConfigValue:
            if bytes.count >= 4 {
                let u = (UInt32(bytes[0]) << 24) | (UInt32(bytes[1]) << 16) | (UInt32(bytes[2]) << 8) | UInt32(bytes[3])
                return .uint32(u)
            } else if bytes.count == 2 {
                let u = (UInt32(bytes[0]) << 8) | UInt32(bytes[1])
                return .uint32(u)
            } else if bytes.count == 1 {
                return .uint32(UInt32(bytes[0]))
            }
            return .data(Data(bytes))
        case ACPPropertyKey.airPlayEnabled, ACPPropertyKey.airPlayOverWAN, ACPPropertyKey.homeKitManaged,
             ACPPropertyKey.snmpEnabled, ACPPropertyKey.snmpOverWAN, ACPPropertyKey.syslogEnabled,
             ACPPropertyKey.allowSetupOverWAN, ACPPropertyKey.legacyAllowSetupOverWAN,
             ACPPropertyKey.diagnosticsEnabled, ACPPropertyKey.wirelessHidden,
             ACPPropertyKey.wirelessGuestEnabled, ACPPropertyKey.natPMPEnabled, ACPPropertyKey.natFlags,
             ACPPropertyKey.igmpSnoopingEnabled, ACPPropertyKey.interferenceRobustness,
             ACPPropertyKey.printerSharingEnabled, ACPPropertyKey.wpsEnabled,
             ACPPropertyKey.diskSharingEnabled:
            if bytes.count == 1 || bytes.count == 2 || bytes.count >= 4 {
                return .bool(bytes.contains { $0 != 0 })
            }
            return .bool(false)
        case ACPPropertyKey.wanMAC:
            if bytes.count == 6 {
                let mac = bytes.map { String(format: "%02X", $0) }.joined(separator: ":")
                return .string(mac)
            }
            return .data(Data(bytes))
        default:
            var trimmed = bytes
            while trimmed.last == 0 {
                trimmed.removeLast()
            }
            if let str = String(bytes: trimmed, encoding: .utf8) {
                return .string(str.trimmingCharacters(in: .newlines))
            }
            return .data(Data(bytes))
        }
    }
}

/// Real ACP wire element (`!4s2I` = 12-byte header + raw value bytes) plus internal typed codec.
public struct ACPWireElement: Sendable, Equatable {
    public static let headerSize = 12

    public let name: String
    public let flags: UInt32
    public let data: Data

    public init(name: String, flags: UInt32 = 0, data: Data) {
        self.name = name
        self.flags = flags
        self.data = data
    }

    public func encode() -> Data {
        var out = Data()
        out.reserveCapacity(Self.headerSize + data.count)
        let nameBytes = Array(name.utf8.prefix(4))
        var padded = [UInt8](repeating: 0, count: 4)
        for i in 0..<nameBytes.count { padded[i] = nameBytes[i] }
        out.append(contentsOf: padded)

        var fBE = flags.bigEndian
        var sBE = UInt32(data.count).bigEndian
        withUnsafeBytes(of: &fBE) { out.append(contentsOf: $0) }
        withUnsafeBytes(of: &sBE) { out.append(contentsOf: $0) }
        out.append(data)
        return out
    }

    /// Builds a `getprop` request body for the given 4-char property names.
    public static func encodeGetPropRequest(names: [String]) -> Data {
        var body = Data()
        for name in names {
            body.append(ACPWireElement(name: name, flags: 0, data: Data([0, 0, 0, 0])).encode())
        }
        return body
    }

    /// Parses a complete sequence of wire elements from a reply buffer until the `\0\0\0\0` end marker.
    public static func decodeStream(_ rawData: Data) -> [ACPWireElement] {
        let data = Data(rawData)
        var elements: [ACPWireElement] = []
        var offset = data.startIndex
        while offset + Self.headerSize <= data.endIndex {
            let nameBytes = Array(data[offset..<(offset + 4)])
            let flags = (UInt32(data[offset + 4]) << 24) | (UInt32(data[offset + 5]) << 16) | (UInt32(data[offset + 6]) << 8) | UInt32(data[offset + 7])
            let size = Int((UInt32(data[offset + 8]) << 24) | (UInt32(data[offset + 9]) << 16) | (UInt32(data[offset + 10]) << 8) | UInt32(data[offset + 11]))
            offset += Self.headerSize

            if nameBytes == [0, 0, 0, 0] {
                break
            }
            guard offset + size <= data.endIndex else {
                break
            }
            let payload = Data(data[offset..<(offset + size)])
            offset += size
            let name = String(bytes: nameBytes, encoding: .isoLatin1) ?? ""
            elements.append(ACPWireElement(name: name, flags: flags, data: payload))
        }
        return elements
    }
}

/// Deterministic binary encoder/decoder for 4-character typed ACP property dictionaries (used by internal fixtures/tests).
public enum ACPPropertyCodec {
    public static func encode(_ properties: [String: ACPPropertyValue]) throws -> Data {
        var out = Data()
        for key in properties.keys.sorted() {
            guard let value = properties[key] else { continue }
            let keyBytes = Array(key.utf8)
            guard keyBytes.count == 4 else {
                throw UserFacingError.invalidInput(field: key, reason: "Property tag must be exactly 4 ASCII characters.")
            }
            out.append(contentsOf: keyBytes)
            out.append(value.typeTag)

            let payload: Data
            switch value {
            case .string(let s):
                payload = Data(s.utf8)
            case .int32(let i):
                var be = i.bigEndian
                payload = withUnsafeBytes(of: &be) { Data($0) }
            case .uint32(let u):
                var be = u.bigEndian
                payload = withUnsafeBytes(of: &be) { Data($0) }
            case .bool(let b):
                payload = Data([b ? 1 : 0])
            case .data(let d):
                payload = d
            }

            var lenBE = UInt32(payload.count).bigEndian
            withUnsafeBytes(of: &lenBE) { out.append(contentsOf: $0) }
            out.append(payload)
        }
        return out
    }

    public static func decode(_ data: Data) throws -> [String: ACPPropertyValue] {
        var result: [String: ACPPropertyValue] = [:]
        var offset = 0

        while offset < data.count {
            guard offset + 9 <= data.count else {
                throw ACPProtocolError.packetTooShort
            }
            let keySlice = data[offset..<(offset + 4)]
            guard let key = String(data: keySlice, encoding: .utf8) else {
                throw ACPProtocolError.bodyLengthMismatch
            }
            let typeTag = data[offset + 4]
            let len = Int(
                (UInt32(data[offset + 5]) << 24) |
                (UInt32(data[offset + 6]) << 16) |
                (UInt32(data[offset + 7]) << 8) |
                UInt32(data[offset + 8])
            )
            offset += 9

            guard offset + len <= data.count else {
                throw ACPProtocolError.bodyLengthMismatch
            }
            let payload = Data(data[offset..<(offset + len)])
            offset += len

            switch typeTag {
            case 1:
                result[key] = .string(String(data: payload, encoding: .utf8) ?? "")
            case 2:
                guard payload.count == 4 else { throw ACPProtocolError.bodyLengthMismatch }
                let raw = (UInt32(payload[0]) << 24) | (UInt32(payload[1]) << 16) | (UInt32(payload[2]) << 8) | UInt32(payload[3])
                result[key] = .int32(Int32(bitPattern: raw))
            case 3:
                guard payload.count == 4 else { throw ACPProtocolError.bodyLengthMismatch }
                let raw = (UInt32(payload[0]) << 24) | (UInt32(payload[1]) << 16) | (UInt32(payload[2]) << 8) | UInt32(payload[3])
                result[key] = .uint32(raw)
            case 4:
                guard payload.count == 1 else { throw ACPProtocolError.bodyLengthMismatch }
                result[key] = .bool(payload[0] != 0)
            case 5:
                result[key] = .data(payload)
            default:
                throw ACPProtocolError.bodyLengthMismatch
            }
        }
        return result
    }
}

public struct ACPPropertyMetadata: Sendable, Equatable {
    public let key: String
    public let label: String
    public let description: String
    public let section: String

    public init(key: String, label: String, description: String, section: String) {
        self.key = key
        self.label = label
        self.description = description
        self.section = section
    }
}

/// Centralized plain-English labels, descriptions, sections, and readable value formatting
/// for AirPort Configuration Protocol (ACP) property keys.
public enum ACPPropertyCatalog {
    private static let entries: [String: ACPPropertyMetadata] = {
        let list: [ACPPropertyMetadata] = [
            // Base Station identity & system
            .init(key: "syNm", label: "Base Station Name", description: "Friendly name shown for this AirPort device on your network.", section: "Base Station"),
            .init(key: "syPW", label: "Base Station Password", description: "Administrator password required to configure this base station.", section: "Base Station"),
            .init(key: "syVs", label: "Firmware Version", description: "Installed AirPort firmware software version.", section: "Base Station"),
            .init(key: "syAP", label: "Model Code", description: "Numeric Apple AirPort hardware identifier (for example, 115 for AirPort Express A1392).", section: "Base Station"),
            .init(key: "waMA", label: "WAN MAC Address", description: "Hardware Ethernet address of the primary WAN network interface.", section: "Base Station"),
            .init(key: "syUT", label: "Uptime", description: "Seconds elapsed since the base station last restarted.", section: "Base Station"),
            .init(key: "acRB", label: "Restart Command", description: "Triggers a soft restart of the base station.", section: "Base Station"),
            .init(key: "raWB", label: "Allow Setup Over WAN", description: "Allows remote administration over the Ethernet WAN port.", section: "Base Station"),
            .init(key: "syWA", label: "Allow Setup Over WAN", description: "Legacy flag controlling remote administration over the WAN port.", section: "Base Station"),
            .init(key: "timz", label: "Time Zone", description: "IANA time zone identifier used for device clocks and logs.", section: "Base Station"),
            .init(key: "syTZ", label: "Time Zone", description: "Legacy time zone identifier used for device clocks and logs.", section: "Base Station"),
            .init(key: "ntSV", label: "NTP Time Server", description: "Network time server hostname used to keep the clock accurate.", section: "Base Station"),
            .init(key: "syNT", label: "NTP Time Server", description: "Legacy network time server hostname.", section: "Base Station"),
            .init(key: "syDG", label: "Diagnostics and Usage", description: "Controls whether diagnostic and usage logs are saved on the device.", section: "Base Station"),
            .init(key: "Prof", label: "Device Profile Container", description: "Full binary CFB0 configuration profile returned by AirPort 7.x firmware.", section: "Base Station"),

            // AirPlay / AirPlay 2
            .init(key: "auRR", label: "AirPlay Enabled", description: "Enables or disables AirPlay and AirPlay 2 audio streaming on this device.", section: "AirPlay"),
            .init(key: "auNN", label: "AirPlay Speaker Name", description: "Speaker name advertised in the AirPlay output menu on Macs, iPhones, and iPads.", section: "AirPlay"),
            .init(key: "auNP", label: "AirPlay Speaker Password", description: "Optional password required before devices can stream audio to this speaker.", section: "AirPlay"),
            .init(key: "aWan", label: "AirPlay Over WAN", description: "Allows AirPlay audio traffic over the WAN port when enabled.", section: "AirPlay"),
            .init(key: "hkSt", label: "HomeKit Managed", description: "Indicates whether Apple Home manages AirPlay access restrictions for this device.", section: "AirPlay"),

            // Wireless
            .init(key: "wiMd", label: "Wireless Network Mode", description: "Operating mode for the Wi-Fi radio (Off, Create, Join, or Extend).", section: "Wireless"),
            .init(key: "wiSS", label: "Wireless Network Name", description: "Primary Wi-Fi network name (SSID).", section: "Wireless"),
            .init(key: "wiSc", label: "Wireless Security", description: "Encryption standard used to protect the Wi-Fi network.", section: "Wireless"),
            .init(key: "wiPW", label: "Wireless Password", description: "Passphrase required to join the Wi-Fi network.", section: "Wireless"),
            .init(key: "wi5N", label: "5 GHz Network Name", description: "Optional separate SSID for the 5 GHz wireless band.", section: "Wireless"),
            .init(key: "wiGE", label: "Guest Network Enabled", description: "Enables or disables the isolated guest Wi-Fi network.", section: "Wireless"),
            .init(key: "wiGS", label: "Guest Network Name", description: "Network name (SSID) broadcast for the guest Wi-Fi network.", section: "Wireless"),
            .init(key: "wiCC", label: "Wireless Country Code", description: "Regulatory country code determining permitted Wi-Fi channels and power.", section: "Wireless"),
            .init(key: "wiC2", label: "2.4 GHz Channel", description: "Fixed channel used by the 2.4 GHz radio, or automatic when unset.", section: "Wireless"),
            .init(key: "wiC5", label: "5 GHz Channel", description: "Fixed channel used by the 5 GHz radio, or automatic when unset.", section: "Wireless"),
            .init(key: "wiHd", label: "Hidden Network", description: "Suppresses broadcasting the Wi-Fi network name in beacon frames.", section: "Wireless"),

            // Internet
            .init(key: "inMd", label: "Internet Connection Method", description: "How the base station obtains its IP address (DHCP, Static IP, or PPPoE).", section: "Internet"),
            .init(key: "inIP", label: "IPv4 Address", description: "Current IPv4 address assigned to the base station.", section: "Internet"),
            .init(key: "inSM", label: "Subnet Mask", description: "IPv4 subnet mask defining the local network size.", section: "Internet"),
            .init(key: "inGW", label: "Router Address", description: "Default gateway IPv4 address for outbound traffic.", section: "Internet"),
            .init(key: "inDN", label: "DNS Servers", description: "Domain Name System servers used to resolve hostnames.", section: "Internet"),
            .init(key: "inDM", label: "Domain Name", description: "Optional local DNS search domain suffix.", section: "Internet"),
            .init(key: "inV6", label: "IPv6 Mode", description: "IPv6 configuration mode (Automatically, Manually, or Link-Local Only).", section: "Internet"),
            .init(key: "waCV", label: "WAN Config Mode", description: "Firmware code indicating DHCP, Static IP, or PPPoE WAN configuration.", section: "Internet"),
            .init(key: "waIP", label: "WAN IPv4 Address", description: "IPv4 address currently assigned to the WAN interface.", section: "Internet"),
            .init(key: "waSM", label: "WAN Subnet Mask", description: "Subnet mask currently applied to the WAN interface.", section: "Internet"),
            .init(key: "waRA", label: "WAN Router Address", description: "Gateway IPv4 address learned or configured on the WAN interface.", section: "Internet"),
            .init(key: "waD1", label: "Primary DNS Server", description: "First DNS server IPv4 address configured on the WAN interface.", section: "Internet"),
            .init(key: "waD2", label: "Secondary DNS Server", description: "Second DNS server IPv4 address configured on the WAN interface.", section: "Internet"),
            .init(key: "waDN", label: "WAN Domain Name", description: "Domain name suffix learned or configured on the WAN interface.", section: "Internet"),
            .init(key: "laIP", label: "LAN IPv4 Address", description: "Internal LAN IPv4 address used by the base station.", section: "Network"),

            // Network & DHCP
            .init(key: "ntMd", label: "Router Mode", description: "Controls routing and DHCP behavior (Off/Bridge Mode, DHCP Only, or DHCP and NAT).", section: "Network"),
            .init(key: "bsRM", label: "Firmware Router Mode", description: "Raw firmware router mode selector.", section: "Network"),
            .init(key: "dhSt", label: "DHCP Range Start", description: "First IPv4 address handed out by the built-in DHCP server.", section: "Network"),
            .init(key: "dhBg", label: "DHCP Range Start", description: "Firmware starting IPv4 address for the DHCP address pool.", section: "Network"),
            .init(key: "dhEn", label: "DHCP Range End", description: "Last IPv4 address handed out by the built-in DHCP server.", section: "Network"),
            .init(key: "dhLs", label: "DHCP Lease Duration", description: "How long DHCP address leases remain valid (in minutes).", section: "Network"),
            .init(key: "dhLe", label: "DHCP Lease Seconds", description: "Raw DHCP lease duration reported by firmware (in seconds).", section: "Network"),
            .init(key: "ntNP", label: "NAT Port Mapping Protocol", description: "Allows local apps to request temporary port forwarding via NAT-PMP.", section: "Network"),
            .init(key: "naFl", label: "NAT Flags", description: "Firmware flag controlling NAT Port Mapping Protocol (NAT-PMP).", section: "Network"),
            .init(key: "ntIG", label: "IGMP Snooping", description: "Optimizes multicast traffic delivery across local network ports.", section: "Network"),

            // Auxiliary hardware
            .init(key: "prEn", label: "Printer Sharing", description: "Shares a USB printer connected to the AirPort Express.", section: "Hardware"),
            .init(key: "prNm", label: "Shared Printer Name", description: "Name advertised on the network for a shared USB printer.", section: "Hardware"),
            .init(key: "wpEn", label: "WPS Enabled", description: "Enables Wi-Fi Protected Setup push-button/PIN pairing.", section: "Hardware"),
            .init(key: "dkEn", label: "Disk Sharing", description: "Enables network sharing for attached storage devices.", section: "Hardware"),

            // Advanced options
            .init(key: "snEn", label: "SNMP Monitoring", description: "Enables read-only SNMP telemetry queries from local network monitors.", section: "Advanced"),
            .init(key: "snAF", label: "SNMP Access Flags", description: "Bitmask controlling SNMP availability (bit 1 disables, bit 0 blocks WAN).", section: "Advanced"),
            .init(key: "syPR", label: "SNMP Community String", description: "Shared secret required for SNMP monitoring queries.", section: "Advanced"),
            .init(key: "snWA", label: "SNMP Over WAN", description: "Permits SNMP queries arriving via the WAN port.", section: "Advanced"),
            .init(key: "lgEn", label: "Remote Syslog", description: "Forwards device diagnostic logs to a remote syslog server.", section: "Advanced"),
            .init(key: "lgSv", label: "Syslog Server", description: "Hostname or IP address receiving remote syslog messages.", section: "Advanced"),
            .init(key: "slCl", label: "Syslog Destination IP", description: "Firmware IPv4 address for forwarding remote syslog messages.", section: "Advanced"),
            .init(key: "slvl", label: "Syslog Level", description: "Minimum severity threshold (0 Emergency through 7 Debug) for logging.", section: "Advanced"),
            .init(key: "lgPt", label: "Syslog Port", description: "UDP port used when sending remote syslog messages.", section: "Advanced"),
            .init(key: "LEDc", label: "Status LED Mode", description: "Controls the front status indicator light (Off, Standard, or Flash).", section: "Advanced"),
            .init(key: "leMd", label: "Status LED Mode", description: "Legacy front status indicator light mode.", section: "Advanced"),
            .init(key: "txPw", label: "Transmit Power", description: "Wi-Fi radio transmit power percentage (10% to 100%).", section: "Advanced"),
            .init(key: "mcRt", label: "Multicast Rate", description: "Minimum wireless data rate for multicast traffic (in Mbps).", section: "Advanced"),
            .init(key: "irEn", label: "Interference Robustness", description: "Adjusts radio thresholds to reduce interference from nearby electronics.", section: "Advanced"),
            .init(key: "etSD", label: "Ethernet Speed / Duplex", description: "Link speed and duplex negotiation mode for the Ethernet port.", section: "Advanced"),
            .init(key: "stRt", label: "Static Routes", description: "Custom static IPv4 routing table entries.", section: "Advanced")
        ]
        var dict: [String: ACPPropertyMetadata] = [:]
        for item in list {
            dict[item.key] = item
        }
        return dict
    }()

    public static func metadata(for key: String) -> ACPPropertyMetadata {
        if let found = entries[key] {
            return found
        }
        let section: String
        if key.hasPrefix("au") || key == ACPPropertyKey.airPlayOverWAN || key == ACPPropertyKey.homeKitManaged {
            section = "AirPlay"
        } else if key.hasPrefix("wi") {
            section = "Wireless"
        } else if key.hasPrefix("in") || key.hasPrefix("wa") {
            section = "Internet"
        } else if key.hasPrefix("nt") || key.hasPrefix("dh") || key.hasPrefix("na") || key.hasPrefix("la") {
            section = "Network"
        } else if key.hasPrefix("sn") || key.hasPrefix("lg") || key.hasPrefix("sl") || key == ACPPropertyKey.statusLEDMode {
            section = "Advanced"
        } else {
            section = "Base Station"
        }
        return ACPPropertyMetadata(
            key: key,
            label: key,
            description: "AirPort configuration property (\(key)).",
            section: section
        )
    }

    public static func label(for key: String) -> String {
        metadata(for: key).label
    }

    public static func description(for key: String) -> String {
        metadata(for: key).description
    }

    public static func section(for key: String) -> String {
        metadata(for: key).section
    }

    public static func formatValue(_ value: ACPPropertyValue?, forKey key: String) -> String {
        guard let value else { return "Not set" }
        if ACPPropertyKey.sensitiveKeys.contains(key) {
            return "[REDACTED]"
        }
        if key == ACPPropertyKey.profileBlob, case let .data(d) = value {
            return "CFB0 Profile (\(d.count) bytes)"
        }
        switch (key, value) {
        case (ACPPropertyKey.routerMode, .uint32(let u)):
            return RouterMode(rawValue: u)?.displayName ?? String(u)
        case (ACPPropertyKey.baseStationRouterMode, .uint32(let u)):
            switch u {
            case 0: return "DHCP and NAT"
            case 1: return "DHCP Only"
            case 3: return "Off (Bridge Mode)"
            default: return String(u)
            }
        case (ACPPropertyKey.wirelessMode, .uint32(let u)):
            return WirelessNetworkMode(rawValue: u)?.displayName ?? String(u)
        case (ACPPropertyKey.wirelessSecurity, .string(let s)):
            return WirelessSecurityMode(rawValue: s)?.displayName ?? (s.isEmpty ? "None" : s)
        case (ACPPropertyKey.internetMode, .string(let s)):
            return InternetConnectionMethod(rawValue: s)?.displayName ?? (s.isEmpty ? "None" : s)
        case (ACPPropertyKey.wanConfigValue, .uint32(let u)):
            switch u {
            case 0x8300: return "DHCP (Automatic)"
            case 0x8400: return "Static IP"
            case 0x8900: return "PPPoE"
            default: return String(format: "0x%04X", u)
            }
        case (ACPPropertyKey.ipv6Mode, .string(let s)):
            return IPv6Mode(rawValue: s)?.displayName ?? (s.isEmpty ? "None" : s)
        case (ACPPropertyKey.statusLEDMode, .uint32(let u)),
             (ACPPropertyKey.legacyStatusLEDMode, .uint32(let u)):
            return StatusLEDMode(rawValue: u)?.displayName ?? String(u)
        case (ACPPropertyKey.dhcpLeaseMinutes, .uint32(let u)):
            return "\(u) minutes"
        case (ACPPropertyKey.dhcpLeaseSeconds, .uint32(let u)):
            return "\(u) seconds"
        case (ACPPropertyKey.transmitPower, .uint32(let u)):
            return "\(u)%"
        case (ACPPropertyKey.multicastRate, .uint32(let u)):
            return "\(u) Mbps"
        case (_, .string(let s)) where s.isEmpty:
            return "None"
        default:
            return value.displayString
        }
    }
}
