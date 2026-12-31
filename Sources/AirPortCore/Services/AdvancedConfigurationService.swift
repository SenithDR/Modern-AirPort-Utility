import Foundation

public protocol AdvancedConfigurationService: Sendable {
    func readAdvancedConfig(session: ACPSession) async throws -> AdvancedConfiguration
    func readDeviceLogs(session: ACPSession) async throws -> [String]
    func stageAdvancedUpdate(current: DeviceConfigurationSnapshot, proposed: AdvancedConfiguration) async throws -> PendingChangeSet
    func stageRawPropertyEdit(current: DeviceConfigurationSnapshot, key: String, value: ACPPropertyValue) async throws -> PendingChangeSet
    func applyAdvancedUpdate(session: ACPSession, changeSet: PendingChangeSet, proposed: AdvancedConfiguration, confirmationToken: String) async throws -> AdvancedConfiguration
}

public final class DefaultAdvancedConfigurationService: AdvancedConfigurationService, @unchecked Sendable {
    private let acpClient: ACPClient
    private let safetyGuard: SafetyGuard

    public init(acpClient: ACPClient, safetyGuard: SafetyGuard) {
        self.acpClient = acpClient
        self.safetyGuard = safetyGuard
    }

    public static func decodeAdvancedConfig(from properties: [String: ACPPropertyValue]) -> AdvancedConfiguration {
        var snmp = SNMPConfiguration()
        if case let .bool(v) = properties[ACPPropertyKey.snmpEnabled] { snmp.isEnabled = v }
        if case let .string(v) = properties[ACPPropertyKey.snmpCommunity], !v.isEmpty { snmp.communityString = SecretValue(v) }
        if case let .bool(v) = properties[ACPPropertyKey.snmpOverWAN] { snmp.allowOverWAN = v }

        var syslog = RemoteSyslogConfiguration()
        if case let .bool(v) = properties[ACPPropertyKey.syslogEnabled] { syslog.isEnabled = v }
        if case let .string(v) = properties[ACPPropertyKey.syslogServer] { syslog.serverHost = v }
        if case let .uint32(v) = properties[ACPPropertyKey.syslogPort] { syslog.port = UInt16(min(v, 65_535)) }

        var ledMode = StatusLEDMode.normal
        if case let .uint32(v) = properties[ACPPropertyKey.statusLEDMode], let mode = StatusLEDMode(rawValue: v) { ledMode = mode }

        var radio = WirelessRadioTuning()
        if case let .uint32(v) = properties[ACPPropertyKey.transmitPower] { radio.transmitPowerPercent = min(max(Int(v), 10), 100) }
        if case let .uint32(v) = properties[ACPPropertyKey.multicastRate] { radio.multicastRateMbps = Int(v) }
        if case let .bool(v) = properties[ACPPropertyKey.interferenceRobustness] { radio.interferenceRobustness = v }

        var ethernet = EthernetPortSettings()
        if case let .string(v) = properties[ACPPropertyKey.ethernetSpeedDuplex] { ethernet.speedDuplex = v }

        let rawEntries = properties.keys.sorted().compactMap { key -> RawPropertyEntry? in
            guard let val = properties[key] else { return nil }
            let meta = ACPPropertyCatalog.metadata(for: key)
            let sensitive = ACPPropertyKey.sensitiveKeys.contains(key)
            let typeName: String
            switch val {
            case .string: typeName = "String"
            case .int32: typeName = "Int32"
            case .uint32: typeName = "UInt32"
            case .bool: typeName = "Bool"
            case .data: typeName = "Data"
            }
            let displayValue = ACPPropertyCatalog.formatValue(val, forKey: key)
            return RawPropertyEntry(
                key: key,
                label: meta.label,
                summary: meta.description,
                typeName: typeName,
                displayValue: displayValue,
                isSensitive: sensitive,
                isReadOnly: key == ACPPropertyKey.firmwareVersion || key == ACPPropertyKey.modelCode || key == ACPPropertyKey.profileBlob
            )
        }

        return AdvancedConfiguration(
            snmp: snmp,
            remoteSyslog: syslog,
            statusLEDMode: ledMode,
            radioTuning: radio,
            ethernetPort: ethernet,
            rawProperties: rawEntries
        )
    }

    public func readAdvancedConfig(session: ACPSession) async throws -> AdvancedConfiguration {
        let props = try await acpClient.readProperties(session: session)
        return Self.decodeAdvancedConfig(from: props)
    }

    public func readDeviceLogs(session: ACPSession) async throws -> [String] {
        try await acpClient.readDeviceLogs(session: session)
    }

    public func stageAdvancedUpdate(current: DeviceConfigurationSnapshot, proposed: AdvancedConfiguration) async throws -> PendingChangeSet {
        let baseline = Self.decodeAdvancedConfig(from: current.properties)
        var merged = current.properties

        if proposed.snmp.isEnabled != baseline.snmp.isEnabled {
            merged[ACPPropertyKey.snmpEnabled] = .bool(proposed.snmp.isEnabled)
        }
        if proposed.snmp.allowOverWAN != baseline.snmp.allowOverWAN {
            merged[ACPPropertyKey.snmpOverWAN] = .bool(proposed.snmp.allowOverWAN)
        }
        if let comm = proposed.snmp.communityString, !comm.isEmpty, comm != baseline.snmp.communityString {
            merged[ACPPropertyKey.snmpCommunity] = .string(comm.unsafeRawValue)
        }
        if proposed.remoteSyslog.isEnabled != baseline.remoteSyslog.isEnabled {
            merged[ACPPropertyKey.syslogEnabled] = .bool(proposed.remoteSyslog.isEnabled)
        }
        if proposed.remoteSyslog.serverHost != baseline.remoteSyslog.serverHost {
            merged[ACPPropertyKey.syslogServer] = .string(proposed.remoteSyslog.serverHost)
        }
        if proposed.remoteSyslog.port != baseline.remoteSyslog.port {
            merged[ACPPropertyKey.syslogPort] = .uint32(UInt32(proposed.remoteSyslog.port))
        }
        if proposed.statusLEDMode != baseline.statusLEDMode {
            merged[ACPPropertyKey.statusLEDMode] = .uint32(proposed.statusLEDMode.rawValue)
        }
        if proposed.radioTuning.transmitPowerPercent != baseline.radioTuning.transmitPowerPercent {
            merged[ACPPropertyKey.transmitPower] = .uint32(UInt32(proposed.radioTuning.transmitPowerPercent))
        }
        if proposed.radioTuning.multicastRateMbps != baseline.radioTuning.multicastRateMbps {
            merged[ACPPropertyKey.multicastRate] = .uint32(UInt32(proposed.radioTuning.multicastRateMbps))
        }
        if proposed.radioTuning.interferenceRobustness != baseline.radioTuning.interferenceRobustness {
            merged[ACPPropertyKey.interferenceRobustness] = .bool(proposed.radioTuning.interferenceRobustness)
        }
        if proposed.ethernetPort.speedDuplex != baseline.ethernetPort.speedDuplex {
            merged[ACPPropertyKey.ethernetSpeedDuplex] = .string(proposed.ethernetPort.speedDuplex)
        }

        return await safetyGuard.previewChanges(current: current, proposedProperties: merged, action: .applyConfiguration)
    }

    public func stageRawPropertyEdit(current: DeviceConfigurationSnapshot, key: String, value: ACPPropertyValue) async throws -> PendingChangeSet {
        guard key.utf8.count == 4 else {
            throw UserFacingError.invalidInput(field: "Property Key", reason: "ACP property keys must be exactly 4 characters.")
        }
        var merged = current.properties
        merged[key] = value
        return await safetyGuard.previewChanges(current: current, proposedProperties: merged, action: .rawPropertyEdit)
    }

    public func applyAdvancedUpdate(
        session: ACPSession,
        changeSet: PendingChangeSet,
        proposed: AdvancedConfiguration,
        confirmationToken: String
    ) async throws -> AdvancedConfiguration {
        var updates: [String: ACPPropertyValue] = [
            ACPPropertyKey.snmpEnabled: .bool(proposed.snmp.isEnabled),
            ACPPropertyKey.snmpOverWAN: .bool(proposed.snmp.allowOverWAN),
            ACPPropertyKey.syslogEnabled: .bool(proposed.remoteSyslog.isEnabled),
            ACPPropertyKey.syslogServer: .string(proposed.remoteSyslog.serverHost),
            ACPPropertyKey.syslogPort: .uint32(UInt32(proposed.remoteSyslog.port)),
            ACPPropertyKey.statusLEDMode: .uint32(proposed.statusLEDMode.rawValue),
            ACPPropertyKey.transmitPower: .uint32(UInt32(proposed.radioTuning.transmitPowerPercent)),
            ACPPropertyKey.multicastRate: .uint32(UInt32(proposed.radioTuning.multicastRateMbps)),
            ACPPropertyKey.interferenceRobustness: .bool(proposed.radioTuning.interferenceRobustness),
            ACPPropertyKey.ethernetSpeedDuplex: .string(proposed.ethernetPort.speedDuplex)
        ]
        if let comm = proposed.snmp.communityString, !comm.isEmpty {
            updates[ACPPropertyKey.snmpCommunity] = .string(comm.unsafeRawValue)
        }
        let changedKeys = Set(changeSet.diffs.map(\.fieldKey))
        let filtered = changedKeys.isEmpty ? updates : updates.filter { changedKeys.contains($0.key) }
        guard !filtered.isEmpty else {
            return proposed
        }
        try await acpClient.writeProperties(session: session, updates: filtered, confirmationToken: confirmationToken)
        return proposed
    }
}
