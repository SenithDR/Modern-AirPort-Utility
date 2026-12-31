import Foundation

public enum SafetyAction: String, Sendable, Equatable, Codable {
    case applyConfiguration
    case restart
    case restoreDefaults
    case rawPropertyEdit
    case flashFirmware
}

public enum WarningLevel: String, Sendable, Equatable, Codable {
    case info
    case caution
    case critical
}

public struct ConfigurationDiffItem: Sendable, Equatable, Codable, Identifiable {
    public var id: String { "\(section).\(fieldKey)" }
    public let section: String
    public let fieldKey: String
    public let fieldLabel: String
    public let oldDisplayValue: String
    public let newDisplayValue: String
    public let isSensitive: Bool

    public init(
        section: String,
        fieldKey: String,
        fieldLabel: String,
        oldDisplayValue: String,
        newDisplayValue: String,
        isSensitive: Bool = false
    ) {
        self.section = section
        self.fieldKey = fieldKey
        self.fieldLabel = fieldLabel
        self.oldDisplayValue = oldDisplayValue
        self.newDisplayValue = newDisplayValue
        self.isSensitive = isSensitive
    }
}

public struct SafetyWarning: Sendable, Equatable, Codable, Identifiable {
    public var id: String { code }
    public let code: String
    public let level: WarningLevel
    public let title: String
    public let message: String

    public init(code: String, level: WarningLevel, title: String, message: String) {
        self.code = code
        self.level = level
        self.title = title
        self.message = message
    }
}

public struct DeviceConfigurationSnapshot: Sendable, Equatable {
    public let deviceId: String
    public let snapshotVersion: String
    public let properties: [String: ACPPropertyValue]
    public let connectionPathIsWireless: Bool

    public init(
        deviceId: String,
        snapshotVersion: String,
        properties: [String: ACPPropertyValue],
        connectionPathIsWireless: Bool = false
    ) {
        self.deviceId = deviceId
        self.snapshotVersion = snapshotVersion
        self.properties = properties
        self.connectionPathIsWireless = connectionPathIsWireless
    }
}

public struct PendingChangeSet: Sendable, Equatable, Codable {
    public let deviceId: String
    public let baseSnapshotVersion: String
    public let diffs: [ConfigurationDiffItem]
    public let warnings: [SafetyWarning]
    public let confirmationToken: String
    public let expiresAt: Date

    public init(
        deviceId: String,
        baseSnapshotVersion: String,
        diffs: [ConfigurationDiffItem],
        warnings: [SafetyWarning],
        confirmationToken: String,
        expiresAt: Date
    ) {
        self.deviceId = deviceId
        self.baseSnapshotVersion = baseSnapshotVersion
        self.diffs = diffs
        self.warnings = warnings
        self.confirmationToken = confirmationToken
        self.expiresAt = expiresAt
    }
}

public protocol SafetyGuard: Sendable {
    func previewChanges(
        current: DeviceConfigurationSnapshot,
        proposedProperties: [String: ACPPropertyValue],
        action: SafetyAction
    ) async -> PendingChangeSet

    func mintToken(forDevice deviceId: String, action: SafetyAction) async -> String

    func validateAndConsume(token: String, forDevice deviceId: String, action: SafetyAction) async throws

    func assertNoConcurrentModification(
        expectedSnapshotVersion: String,
        currentSnapshotVersion: String
    ) throws
}

public actor DefaultSafetyGuard: SafetyGuard {
    private struct TokenRecord {
        let deviceId: String
        let action: SafetyAction
        let expiresAt: Date
    }

    private var activeTokens: [String: TokenRecord] = [:]
    private let tokenLifetimeSeconds: TimeInterval
    private let nowProvider: @Sendable () -> Date

    public init(
        tokenLifetimeSeconds: TimeInterval = 300,
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.tokenLifetimeSeconds = tokenLifetimeSeconds
        self.nowProvider = nowProvider
    }

    public func previewChanges(
        current: DeviceConfigurationSnapshot,
        proposedProperties: [String: ACPPropertyValue],
        action: SafetyAction = .applyConfiguration
    ) async -> PendingChangeSet {
        var diffs: [ConfigurationDiffItem] = []
        var warnings: [SafetyWarning] = []

        let allKeys = Set(current.properties.keys).union(proposedProperties.keys).sorted()
        for key in allKeys {
            let oldVal = current.properties[key]
            let newVal = proposedProperties[key]
            guard oldVal != newVal else { continue }
            if oldVal == nil, case .string(let s) = newVal, s.isEmpty {
                continue
            }

            let isSensitive = ACPPropertyKey.sensitiveKeys.contains(key)
            let meta = ACPPropertyCatalog.metadata(for: key)
            diffs.append(ConfigurationDiffItem(
                section: meta.section,
                fieldKey: key,
                fieldLabel: meta.label,
                oldDisplayValue: isSensitive ? (oldVal == nil ? "Not set" : "[REDACTED]") : ACPPropertyCatalog.formatValue(oldVal, forKey: key),
                newDisplayValue: isSensitive ? (newVal == nil ? "Cleared" : "[REDACTED]") : (newVal == nil ? "Removed" : ACPPropertyCatalog.formatValue(newVal, forKey: key)),
                isSensitive: isSensitive
            ))
        }

        // Detect self-lockout risks.
        if let newWiFiMode = proposedProperties[ACPPropertyKey.wirelessMode],
           newWiFiMode == .uint32(0),
           current.properties[ACPPropertyKey.wirelessMode] != .uint32(0),
           current.connectionPathIsWireless {
            warnings.append(SafetyWarning(
                code: "LOCKOUT_WIFI_OFF",
                level: .critical,
                title: "Wireless Connection Will Disconnect",
                message: "Turning Wi-Fi off while connected wirelessly will disconnect your current management session. Connect via Ethernet to continue managing this device."
            ))
        }

        if let newRouterMode = proposedProperties[ACPPropertyKey.routerMode],
           newRouterMode != current.properties[ACPPropertyKey.routerMode] {
            warnings.append(SafetyWarning(
                code: "NETWORK_ROUTER_MODE_CHANGE",
                level: .caution,
                title: "Network Mode Will Restart",
                message: "Changing router mode (for example, switching to Bridge Mode) may temporarily interrupt network traffic and assign a new IP address."
            ))
        }

        if action == .rawPropertyEdit {
            warnings.append(SafetyWarning(
                code: "RAW_PROPERTY_EDIT",
                level: .critical,
                title: "Backup Recommended Before Raw Edit",
                message: "Editing raw device properties directly can disrupt connectivity. Export a configuration backup before confirming."
            ))
        }

        let token = mintTokenInternal(forDevice: current.deviceId, action: action)
        return PendingChangeSet(
            deviceId: current.deviceId,
            baseSnapshotVersion: current.snapshotVersion,
            diffs: diffs,
            warnings: warnings,
            confirmationToken: token,
            expiresAt: nowProvider().addingTimeInterval(tokenLifetimeSeconds)
        )
    }

    public func mintToken(forDevice deviceId: String, action: SafetyAction) async -> String {
        mintTokenInternal(forDevice: deviceId, action: action)
    }

    public func validateAndConsume(token: String, forDevice deviceId: String, action: SafetyAction) async throws {
        guard let record = activeTokens[token] else {
            throw UserFacingError.invalidConfirmationToken()
        }
        activeTokens.removeValue(forKey: token)
        guard record.deviceId == deviceId,
              record.action == action,
              record.expiresAt >= nowProvider() else {
            throw UserFacingError.invalidConfirmationToken()
        }
    }

    nonisolated public func assertNoConcurrentModification(
        expectedSnapshotVersion: String,
        currentSnapshotVersion: String
    ) throws {
        guard expectedSnapshotVersion == currentSnapshotVersion else {
            throw UserFacingError.concurrentEditConflict()
        }
    }

    private func mintTokenInternal(forDevice deviceId: String, action: SafetyAction) -> String {
        let token = UUID().uuidString
        activeTokens[token] = TokenRecord(
            deviceId: deviceId,
            action: action,
            expiresAt: nowProvider().addingTimeInterval(tokenLifetimeSeconds)
        )
        return token
    }

    private func sectionName(for key: String) -> String {
        if key.hasPrefix("au") || key == ACPPropertyKey.airPlayOverWAN || key == ACPPropertyKey.homeKitManaged { return "AirPlay" }
        if key.hasPrefix("wi") { return "Wireless" }
        if key.hasPrefix("in") { return "Internet" }
        if key.hasPrefix("nt") || key.hasPrefix("dh") { return "Network" }
        if key.hasPrefix("sn") || key.hasPrefix("lg") || key == ACPPropertyKey.statusLEDMode || key == ACPPropertyKey.transmitPower || key == ACPPropertyKey.snmpCommunity {
            return "Advanced"
        }
        return "Base Station"
    }

    private func friendlyLabel(for key: String) -> String {
        switch key {
        case ACPPropertyKey.baseStationName: return "Base Station Name"
        case ACPPropertyKey.baseStationPassword: return "Base Station Password"
        case ACPPropertyKey.airPlayEnabled: return "AirPlay Enabled"
        case ACPPropertyKey.airPlaySpeakerName: return "AirPlay Speaker Name"
        case ACPPropertyKey.airPlayPassword: return "AirPlay Speaker Password"
        case ACPPropertyKey.airPlayOverWAN: return "AirPlay over WAN"
        case ACPPropertyKey.wirelessMode: return "Wireless Network Mode"
        case ACPPropertyKey.wirelessSSID: return "Wireless Network Name"
        case ACPPropertyKey.wirelessPassphrase: return "Wireless Password"
        case ACPPropertyKey.routerMode: return "Router Mode"
        case ACPPropertyKey.snmpEnabled: return "SNMP Monitoring"
        case ACPPropertyKey.snmpCommunity: return "SNMP Community String"
        case ACPPropertyKey.syslogEnabled: return "Remote Syslog"
        case ACPPropertyKey.syslogServer: return "Syslog Server"
        case ACPPropertyKey.statusLEDMode: return "Status LED Mode"
        case ACPPropertyKey.transmitPower: return "Transmit Power"
        default: return key
        }
    }
}
