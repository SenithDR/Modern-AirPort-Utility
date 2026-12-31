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
    public static let allowSetupOverWAN = "syWA"
    public static let timeZone = "syTZ"
    public static let ntpServer = "syNT"
    public static let diagnosticsEnabled = "syDG"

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

    // Internet & Network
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

    // Auxiliary hardware
    public static let printerSharingEnabled = "prEn"
    public static let printerName = "prNm"
    public static let wpsEnabled = "wpEn"
    public static let diskSharingEnabled = "dkEn"

    // Advanced Options (beyond modern AirPort Utility)
    public static let snmpEnabled = "snEn"
    public static let snmpCommunity = "syPR"
    public static let snmpOverWAN = "snWA"
    public static let syslogEnabled = "lgEn"
    public static let syslogServer = "lgSv"
    public static let syslogPort = "lgPt"
    public static let statusLEDMode = "leMd"
    public static let transmitPower = "txPw"
    public static let multicastRate = "mcRt"
    public static let interferenceRobustness = "irEn"
    public static let ethernetSpeedDuplex = "etSD"
    public static let staticRoutes = "stRt"

    /// Keys that hold secrets and MUST always be masked in diffs, inspectors, and logs.
    public static let sensitiveKeys: Set<String> = [
        baseStationPassword,
        airPlayPassword,
        wirelessPassphrase,
        snmpCommunity
    ]

    /// Standard read-only property list queried during AirPort Express inspection.
    public static let standardReadKeys: [String] = [
        baseStationName, modelCode, firmwareVersion, wanMAC, uptime,
        airPlayEnabled, airPlaySpeakerName, airPlayPassword, airPlayOverWAN,
        wirelessMode, wirelessSSID, routerMode,
        snmpCommunity, syslogServer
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
        switch self {
        case .string(let s):
            var d = Data(s.utf8)
            d.append(0)
            return d
        case .int32(let i):
            var be = i.bigEndian
            return withUnsafeBytes(of: &be) { Data($0) }
        case .uint32(let u):
            var be = u.bigEndian
            return withUnsafeBytes(of: &be) { Data($0) }
        case .bool(let b):
            var be = UInt32(b ? 1 : 0).bigEndian
            return withUnsafeBytes(of: &be) { Data($0) }
        case .data(let d):
            return d
        }
    }

    /// Decodes raw ACP wire bytes into a typed `ACPPropertyValue` based on the 4-char key.
    public static func fromWireBytes(_ data: Data, forKey key: String) -> ACPPropertyValue {
        switch key {
        case ACPPropertyKey.modelCode, ACPPropertyKey.uptime, ACPPropertyKey.wirelessMode,
             ACPPropertyKey.routerMode, ACPPropertyKey.statusLEDMode, ACPPropertyKey.transmitPower,
             ACPPropertyKey.syslogPort, ACPPropertyKey.multicastRate, ACPPropertyKey.dhcpLeaseMinutes:
            if data.count >= 4 {
                let u = (UInt32(data[0]) << 24) | (UInt32(data[1]) << 16) | (UInt32(data[2]) << 8) | UInt32(data[3])
                return .uint32(u)
            } else if data.count == 1 {
                return .uint32(UInt32(data[0]))
            }
            return .data(data)
        case ACPPropertyKey.airPlayEnabled, ACPPropertyKey.airPlayOverWAN, ACPPropertyKey.homeKitManaged,
             ACPPropertyKey.snmpEnabled, ACPPropertyKey.snmpOverWAN, ACPPropertyKey.syslogEnabled,
             ACPPropertyKey.allowSetupOverWAN, ACPPropertyKey.diagnosticsEnabled, ACPPropertyKey.wirelessHidden,
             ACPPropertyKey.wirelessGuestEnabled, ACPPropertyKey.natPMPEnabled, ACPPropertyKey.igmpSnoopingEnabled,
             ACPPropertyKey.interferenceRobustness, ACPPropertyKey.printerSharingEnabled, ACPPropertyKey.wpsEnabled,
             ACPPropertyKey.diskSharingEnabled:
            if data.count == 1 {
                return .bool(data[0] != 0)
            } else if data.count >= 4 {
                let u = (UInt32(data[0]) << 24) | (UInt32(data[1]) << 16) | (UInt32(data[2]) << 8) | UInt32(data[3])
                return .bool(u != 0)
            }
            return .bool(false)
        case ACPPropertyKey.wanMAC:
            if data.count == 6 {
                let mac = data.map { String(format: "%02X", $0) }.joined(separator: ":")
                return .string(mac)
            }
            return .data(data)
        default:
            var trimmed = data
            while trimmed.last == 0 {
                trimmed.removeLast()
            }
            if let str = String(data: trimmed, encoding: .utf8) {
                return .string(str.trimmingCharacters(in: .newlines))
            }
            return .data(data)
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
