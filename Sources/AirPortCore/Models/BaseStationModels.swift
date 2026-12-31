import Foundation

public enum ConnectionPath: String, Sendable, Equatable, Codable {
    case ethernet
    case wifiClient
    case wifiExtend
    case unknown

    public var displayName: String {
        switch self {
        case .ethernet: return "Ethernet"
        case .wifiClient: return "Wi-Fi (Client Mode)"
        case .wifiExtend: return "Wi-Fi (Extended)"
        case .unknown: return "Unknown"
        }
    }
}

public enum HealthStatus: String, Sendable, Equatable, Codable {
    case healthy
    case warning
    case offline
    case unsupported

    public var displayName: String {
        switch self {
        case .healthy: return "Online"
        case .warning: return "Attention Required"
        case .offline: return "Offline"
        case .unsupported: return "Unsupported Model"
        }
    }
}

public enum WarningSeverity: String, Sendable, Equatable, Codable {
    case info
    case caution
    case critical
}

public struct DeviceCapabilityProfile: Sendable, Equatable, Codable {
    public let supportsAirPlay: Bool
    public let supportsAirPlay2: Bool
    public let supportsUSBPrinter: Bool
    public let supportsWPS: Bool
    public let supportsDisksAndFileSharing: Bool
    public let supportsDualBandWiFi: Bool
    public let supportsSNMP: Bool
    public let supportsRemoteSyslog: Bool
    public let isSupportedFirmwareFamily: Bool

    public init(
        supportsAirPlay: Bool,
        supportsAirPlay2: Bool,
        supportsUSBPrinter: Bool,
        supportsWPS: Bool,
        supportsDisksAndFileSharing: Bool,
        supportsDualBandWiFi: Bool,
        supportsSNMP: Bool,
        supportsRemoteSyslog: Bool,
        isSupportedFirmwareFamily: Bool
    ) {
        self.supportsAirPlay = supportsAirPlay
        self.supportsAirPlay2 = supportsAirPlay2
        self.supportsUSBPrinter = supportsUSBPrinter
        self.supportsWPS = supportsWPS
        self.supportsDisksAndFileSharing = supportsDisksAndFileSharing
        self.supportsDualBandWiFi = supportsDualBandWiFi
        self.supportsSNMP = supportsSNMP
        self.supportsRemoteSyslog = supportsRemoteSyslog
        self.isSupportedFirmwareFamily = isSupportedFirmwareFamily
    }

    public static func forModel(_ modelIdentifier: String, firmwareVersion: String) -> DeviceCapabilityProfile {
        let supported = HardwareSupportEvaluator.isSupported(modelIdentifier: modelIdentifier, firmwareVersion: firmwareVersion)
        let isExpressA1392 = modelIdentifier == "AirPort10,115"
        let isExpress = isExpressA1392 || modelIdentifier.contains("AirPort4,107") || modelIdentifier.lowercased().contains("express")
        let isDiskModel = modelIdentifier.hasPrefix("TimeCapsule") || modelIdentifier == "AirPort10,117" || modelIdentifier == "AirPort10,118"
        let airPlay2 = isExpressA1392 && supported

        return DeviceCapabilityProfile(
            supportsAirPlay: isExpress,
            supportsAirPlay2: airPlay2,
            supportsUSBPrinter: supported,
            supportsWPS: supported,
            supportsDisksAndFileSharing: isDiskModel && supported,
            supportsDualBandWiFi: isExpressA1392 || modelIdentifier.hasPrefix("AirPort10,"),
            supportsSNMP: supported,
            supportsRemoteSyslog: supported,
            isSupportedFirmwareFamily: supported
        )
    }

    public static func modelDisplayName(for modelIdentifier: String) -> String {
        switch modelIdentifier {
        case "AirPort10,115": return "AirPort Express (2nd Generation, A1392)"
        case "AirPort4,107": return "AirPort Express (1st Generation, A1264)"
        case "AirPort10,117": return "AirPort Extreme (6th Generation, A1521)"
        case "AirPort10,118": return "AirPort Time Capsule (A1470)"
        case "AirPort4,102": return "AirPort Express (802.11g, Legacy)"
        default: return modelIdentifier
        }
    }
}

public struct DeviceWarning: Sendable, Equatable, Codable, Identifiable {
    public var id: String { code }
    public let code: String
    public let severity: WarningSeverity
    public let title: String
    public let explanation: String

    public init(code: String, severity: WarningSeverity, title: String, explanation: String) {
        self.code = code
        self.severity = severity
        self.title = title
        self.explanation = explanation
    }
}

public struct ConnectedClient: Sendable, Equatable, Codable, Identifiable {
    public let id: String
    public let name: String?
    public let ipAddress: String?
    public let macAddress: String
    public let interfaceType: String
    public let signalStrengthRSSI: Int?
    public let dataRateMbps: Int?

    public init(
        name: String? = nil,
        ipAddress: String? = nil,
        macAddress: String,
        interfaceType: String,
        signalStrengthRSSI: Int? = nil,
        dataRateMbps: Int? = nil
    ) {
        let normalized = AirPortBaseStation.normalizeMAC(macAddress) ?? macAddress.uppercased()
        self.id = normalized
        self.name = name
        self.ipAddress = ipAddress
        self.macAddress = normalized
        self.interfaceType = interfaceType
        self.signalStrengthRSSI = signalStrengthRSSI
        self.dataRateMbps = dataRateMbps
    }
}

public struct AirPortBaseStation: Sendable, Equatable, Codable, Identifiable {
    public let id: String
    public let name: String
    public let modelIdentifier: String
    public let modelDisplayName: String
    public let ipAddress: String
    public let hostname: String?
    public let macAddress: String?
    public let firmwareVersion: String
    public let airPlaySpeakerName: String?
    public let connectionPath: ConnectionPath
    public let healthStatus: HealthStatus
    public let warnings: [DeviceWarning]
    public let capabilities: DeviceCapabilityProfile
    public let isHomeKitManaged: Bool
    public let lastSeenAt: Date

    public init(
        id: String,
        name: String,
        modelIdentifier: String,
        ipAddress: String,
        hostname: String? = nil,
        macAddress: String? = nil,
        firmwareVersion: String,
        airPlaySpeakerName: String? = nil,
        connectionPath: ConnectionPath = .unknown,
        healthStatus: HealthStatus? = nil,
        warnings: [DeviceWarning] = [],
        isHomeKitManaged: Bool = false,
        lastSeenAt: Date = Date()
    ) {
        let trimmedName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(63))
        let normalizedMAC = macAddress.flatMap { Self.normalizeMAC($0) }
        let caps = DeviceCapabilityProfile.forModel(modelIdentifier, firmwareVersion: firmwareVersion)

        self.id = normalizedMAC ?? id
        self.name = trimmedName.isEmpty ? ipAddress : trimmedName
        self.modelIdentifier = modelIdentifier
        self.modelDisplayName = DeviceCapabilityProfile.modelDisplayName(for: modelIdentifier)
        self.ipAddress = ipAddress
        self.hostname = hostname
        self.macAddress = normalizedMAC
        self.firmwareVersion = firmwareVersion
        self.airPlaySpeakerName = airPlaySpeakerName
        self.connectionPath = connectionPath
        self.capabilities = caps
        self.isHomeKitManaged = isHomeKitManaged
        self.lastSeenAt = lastSeenAt

        if let healthStatus {
            self.healthStatus = healthStatus
        } else if !caps.isSupportedFirmwareFamily {
            self.healthStatus = .unsupported
        } else if !warnings.isEmpty {
            self.healthStatus = .warning
        } else {
            self.healthStatus = .healthy
        }
        self.warnings = warnings
    }

    public static func normalizeMAC(_ raw: String) -> String? {
        let hexOnly = raw.uppercased().filter { $0.isHexDigit }
        guard hexOnly.count == 12 else { return nil }
        var pairs: [String] = []
        var idx = hexOnly.startIndex
        for _ in 0..<6 {
            let next = hexOnly.index(idx, offsetBy: 2)
            pairs.append(String(hexOnly[idx..<next]))
            idx = next
        }
        return pairs.joined(separator: ":")
    }

    /// Merges Bonjour discovery updates without dropping the active authenticated device
    /// or losing its canonical ID, direct IP, or session metadata during brief service restarts.
    public static func mergeDiscovered(
        _ discovered: [AirPortBaseStation],
        existing: [AirPortBaseStation],
        activeDeviceId: String?,
        activeMAC: String?,
        activeHost: String?
    ) -> [AirPortBaseStation] {
        var result: [AirPortBaseStation] = []
        var matchedExistingIDs: Set<String> = []
        let normalizedActiveMAC = activeMAC.flatMap { normalizeMAC($0) }

        for found in discovered {
            let match = existing.first { item in
                item.id == found.id ||
                (item.macAddress != nil && item.macAddress == found.macAddress) ||
                item.ipAddress == found.ipAddress ||
                (item.hostname != nil && item.hostname == found.hostname)
            }
            if let match {
                matchedExistingIDs.insert(match.id)
                let preferExistingIP = (match.id == activeDeviceId) || (match.ipAddress == activeHost)
                result.append(AirPortBaseStation(
                    id: match.id,
                    name: found.name,
                    modelIdentifier: found.modelIdentifier,
                    ipAddress: preferExistingIP ? match.ipAddress : found.ipAddress,
                    hostname: found.hostname ?? match.hostname,
                    macAddress: found.macAddress ?? match.macAddress,
                    firmwareVersion: found.firmwareVersion,
                    airPlaySpeakerName: found.airPlaySpeakerName ?? match.airPlaySpeakerName,
                    connectionPath: found.connectionPath != .unknown ? found.connectionPath : match.connectionPath,
                    warnings: found.warnings.isEmpty ? match.warnings : found.warnings,
                    isHomeKitManaged: found.isHomeKitManaged || match.isHomeKitManaged,
                    lastSeenAt: found.lastSeenAt
                ))
            } else {
                result.append(found)
            }
        }

        // Keep the active authenticated device visible if Bonjour briefly drops it during reload.
        if activeDeviceId != nil || normalizedActiveMAC != nil || activeHost != nil {
            for item in existing where !matchedExistingIDs.contains(item.id) {
                let isActive = (activeDeviceId != nil && item.id == activeDeviceId) ||
                    (normalizedActiveMAC != nil && item.macAddress == normalizedActiveMAC) ||
                    (activeHost != nil && (item.ipAddress == activeHost || item.hostname == activeHost))
                if isActive {
                    result.append(item)
                }
            }
        }

        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
