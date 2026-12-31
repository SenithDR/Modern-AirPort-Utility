import Foundation

public protocol BackupService: Sendable {
    func exportBackup(
        snapshot: DeviceConfigurationSnapshot,
        modelIdentifier: String,
        firmwareVersion: String,
        format: BackupFormat,
        sections: Set<BackupSection>
    ) throws -> ConfigurationBackup

    func importBackup(
        data: Data,
        format: BackupFormat,
        deviceId: String,
        selectedSections: Set<BackupSection>?
    ) throws -> DeviceConfigurationSnapshot
}

private struct NativeBackupEnvelope: Codable {
    let schemaVersion: String
    let exportedAt: Date
    let sourceModelIdentifier: String
    let sourceFirmwareVersion: String
    let sections: [String]
    let stringProperties: [String: String]
    let intProperties: [String: Int]
    let boolProperties: [String: Bool]
}

/// Dual-format backup codec:
/// - `.baseconfig`: Apple property-list XML format for AirPort Utility interoperability.
/// - `.apxconfig`: Native versioned JSON format preserving Advanced Options unsupported by `.baseconfig`.
public final class DefaultBackupService: BackupService, @unchecked Sendable {
    public init() {}

    public func exportBackup(
        snapshot: DeviceConfigurationSnapshot,
        modelIdentifier: String,
        firmwareVersion: String,
        format: BackupFormat,
        sections: Set<BackupSection>
    ) throws -> ConfigurationBackup {
        let filtered = snapshot.properties.filter { key, _ in
            guard let section = Self.section(for: key) else { return false }
            guard sections.contains(section) else { return false }
            if format == .baseconfig && section == .advancedOptions {
                return false
            }
            return true
        }

        let payload: Data
        switch format {
        case .baseconfig:
            var plistDict: [String: Any] = [:]
            for (k, v) in filtered {
                switch v {
                case .string(let s): plistDict[k] = s
                case .int32(let i): plistDict[k] = Int(i)
                case .uint32(let u): plistDict[k] = Int(u)
                case .bool(let b): plistDict[k] = b
                case .data(let d): plistDict[k] = d
                }
            }
            payload = try PropertyListSerialization.data(fromPropertyList: plistDict, format: .xml, options: 0)
        case .apxconfig:
            var strings: [String: String] = [:]
            var ints: [String: Int] = [:]
            var bools: [String: Bool] = [:]
            for (k, v) in filtered {
                switch v {
                case .string(let s): strings[k] = s
                case .int32(let i): ints[k] = Int(i)
                case .uint32(let u): ints[k] = Int(u)
                case .bool(let b): bools[k] = b
                case .data(let d): strings[k] = d.base64EncodedString()
                }
            }
            let envelope = NativeBackupEnvelope(
                schemaVersion: "1.0",
                exportedAt: Date(),
                sourceModelIdentifier: modelIdentifier,
                sourceFirmwareVersion: firmwareVersion,
                sections: sections.map(\.rawValue).sorted(),
                stringProperties: strings,
                intProperties: ints,
                boolProperties: bools
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            payload = try encoder.encode(envelope)
        }

        return ConfigurationBackup(
            format: format,
            schemaVersion: "1.0",
            exportedAt: Date(),
            sourceModelIdentifier: modelIdentifier,
            sourceFirmwareVersion: firmwareVersion,
            includesAdvancedOptions: format == .apxconfig && sections.contains(.advancedOptions),
            sections: format == .baseconfig ? sections.subtracting([.advancedOptions]) : sections,
            payload: payload
        )
    }

    public func importBackup(
        data: Data,
        format: BackupFormat,
        deviceId: String,
        selectedSections: Set<BackupSection>? = nil
    ) throws -> DeviceConfigurationSnapshot {
        var props: [String: ACPPropertyValue] = [:]

        switch format {
        case .baseconfig:
            var fmt = PropertyListSerialization.PropertyListFormat.xml
            guard let dict = try PropertyListSerialization.propertyList(from: data, options: [], format: &fmt) as? [String: Any] else {
                throw UserFacingError.invalidInput(field: "Backup File", reason: "The selected .baseconfig file could not be read.")
            }
            for (k, v) in dict {
                if let s = v as? String {
                    props[k] = .string(s)
                } else if let n = v as? NSNumber {
                    if CFGetTypeID(n) == CFBooleanGetTypeID() {
                        props[k] = .bool(n.boolValue)
                    } else {
                        props[k] = .uint32(UInt32(max(0, n.intValue)))
                    }
                } else if let d = v as? Data {
                    props[k] = .data(d)
                }
            }
        case .apxconfig:
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let envelope = try decoder.decode(NativeBackupEnvelope.self, from: data)
            for (k, v) in envelope.stringProperties { props[k] = .string(v) }
            for (k, v) in envelope.intProperties { props[k] = .uint32(UInt32(max(0, v))) }
            for (k, v) in envelope.boolProperties { props[k] = .bool(v) }
        }

        if let selectedSections {
            props = props.filter { key, _ in
                guard let section = Self.section(for: key) else { return false }
                return selectedSections.contains(section)
            }
        }

        return DeviceConfigurationSnapshot(
            deviceId: deviceId,
            snapshotVersion: "import-\(UUID().uuidString)",
            properties: props
        )
    }

    public static func section(for key: String) -> BackupSection? {
        if key.hasPrefix("au") || key == ACPPropertyKey.airPlayOverWAN || key == ACPPropertyKey.homeKitManaged { return .airPlay }
        if key.hasPrefix("wi") { return .wireless }
        if key.hasPrefix("in") { return .internet }
        if key.hasPrefix("nt") || key.hasPrefix("dh") { return .network }
        if key.hasPrefix("pr") || key.hasPrefix("wp") || key.hasPrefix("dk") { return .auxiliaryHardware }
        if key.hasPrefix("sn") || key.hasPrefix("lg") || key == ACPPropertyKey.snmpCommunity ||
            key == ACPPropertyKey.statusLEDMode || key == ACPPropertyKey.transmitPower ||
            key == ACPPropertyKey.multicastRate || key == ACPPropertyKey.interferenceRobustness ||
            key == ACPPropertyKey.ethernetSpeedDuplex || key == ACPPropertyKey.staticRoutes {
            return .advancedOptions
        }
        return .baseStation
    }
}
