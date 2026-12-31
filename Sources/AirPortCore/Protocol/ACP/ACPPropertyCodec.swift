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
