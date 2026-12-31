import Foundation

public protocol ConfigurationService: Sendable {
    func readCoreConfig(session: ACPSession) async throws -> CoreConfigurationSnapshot
    func validate(proposed: CoreConfigurationSnapshot) throws
    func stageCoreUpdate(current: DeviceConfigurationSnapshot, proposed: CoreConfigurationSnapshot) async throws -> PendingChangeSet
    func applyCoreUpdate(session: ACPSession, changeSet: PendingChangeSet, proposed: CoreConfigurationSnapshot, confirmationToken: String) async throws -> CoreConfigurationSnapshot
}

public final class DefaultConfigurationService: ConfigurationService, @unchecked Sendable {
    private let acpClient: ACPClient
    private let safetyGuard: SafetyGuard

    public init(acpClient: ACPClient, safetyGuard: SafetyGuard) {
        self.acpClient = acpClient
        self.safetyGuard = safetyGuard
    }

    public static func decodeCoreConfig(from properties: [String: ACPPropertyValue]) -> CoreConfigurationSnapshot {
        var base = BaseStationConfiguration()
        if case let .string(v) = properties[ACPPropertyKey.baseStationName] { base.name = v }
        if case let .bool(v) = properties[ACPPropertyKey.allowSetupOverWAN] { base.allowSetupOverWAN = v }
        if case let .string(v) = properties[ACPPropertyKey.timeZone] { base.timeZoneIdentifier = v }
        if case let .string(v) = properties[ACPPropertyKey.ntpServer] { base.ntpServer = v }
        if case let .bool(v) = properties[ACPPropertyKey.diagnosticsEnabled] { base.saveDiagnosticsAndUsage = v }

        var internet = InternetConfiguration()
        if case let .string(v) = properties[ACPPropertyKey.internetMode], let m = InternetConnectionMethod(rawValue: v) { internet.connectionMethod = m }
        if case let .string(v) = properties[ACPPropertyKey.ipv4Address] { internet.ipv4Address = v }
        if case let .string(v) = properties[ACPPropertyKey.subnetMask] { internet.subnetMask = v }
        if case let .string(v) = properties[ACPPropertyKey.routerAddress] { internet.routerAddress = v }
        if case let .string(v) = properties[ACPPropertyKey.dnsServers] {
            internet.dnsServers = v.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if case let .string(v) = properties[ACPPropertyKey.domainName] { internet.domainName = v }
        if case let .string(v) = properties[ACPPropertyKey.ipv6Mode], let m = IPv6Mode(rawValue: v) { internet.ipv6Mode = m }

        var wireless = WirelessConfiguration()
        if case let .uint32(v) = properties[ACPPropertyKey.wirelessMode], let m = WirelessNetworkMode(rawValue: v) { wireless.networkMode = m }
        if case let .string(v) = properties[ACPPropertyKey.wirelessSSID] { wireless.ssid = v }
        if case let .string(v) = properties[ACPPropertyKey.wirelessSecurity], let s = WirelessSecurityMode(rawValue: v) { wireless.securityMode = s }
        if case let .string(v) = properties[ACPPropertyKey.wireless5GHzName] { wireless.separate5GHzNetworkName = v }
        if case let .bool(v) = properties[ACPPropertyKey.wirelessGuestEnabled] { wireless.guestNetworkEnabled = v }
        if case let .string(v) = properties[ACPPropertyKey.wirelessGuestSSID] { wireless.guestNetworkSSID = v }
        if case let .string(v) = properties[ACPPropertyKey.wirelessCountry] { wireless.countryCode = v }
        if case let .uint32(v) = properties[ACPPropertyKey.wirelessChannel24], v > 0 { wireless.channel24GHz = Int(v) }
        if case let .uint32(v) = properties[ACPPropertyKey.wirelessChannel5], v > 0 { wireless.channel5GHz = Int(v) }
        if case let .bool(v) = properties[ACPPropertyKey.wirelessHidden] { wireless.hiddenNetwork = v }

        var network = NetworkConfiguration()
        if case let .uint32(v) = properties[ACPPropertyKey.routerMode], let m = RouterMode(rawValue: v) { network.routerMode = m }
        if case let .string(v) = properties[ACPPropertyKey.dhcpStart] { network.dhcpRangeStart = v }
        if case let .string(v) = properties[ACPPropertyKey.dhcpEnd] { network.dhcpRangeEnd = v }
        if case let .uint32(v) = properties[ACPPropertyKey.dhcpLeaseMinutes] { network.dhcpLeaseMinutes = Int(v) }
        if case let .bool(v) = properties[ACPPropertyKey.natPMPEnabled] { network.natPMPEnabled = v }
        if case let .bool(v) = properties[ACPPropertyKey.igmpSnoopingEnabled] { network.igmpSnoopingEnabled = v }

        return CoreConfigurationSnapshot(baseStation: base, internet: internet, wireless: wireless, network: network)
    }

    public static func encodeCoreUpdates(from config: CoreConfigurationSnapshot) throws -> [String: ACPPropertyValue] {
        try config.validate()
        return encodeCoreDictionary(from: config)
    }

    private static func encodeCoreDictionary(from config: CoreConfigurationSnapshot) -> [String: ACPPropertyValue] {
        var updates: [String: ACPPropertyValue] = [
            ACPPropertyKey.baseStationName: .string(config.baseStation.name.trimmingCharacters(in: .whitespacesAndNewlines)),
            ACPPropertyKey.allowSetupOverWAN: .bool(config.baseStation.allowSetupOverWAN),
            ACPPropertyKey.timeZone: .string(config.baseStation.timeZoneIdentifier),
            ACPPropertyKey.ntpServer: .string(config.baseStation.ntpServer),
            ACPPropertyKey.diagnosticsEnabled: .bool(config.baseStation.saveDiagnosticsAndUsage),
            ACPPropertyKey.internetMode: .string(config.internet.connectionMethod.rawValue),
            ACPPropertyKey.ipv4Address: .string(config.internet.ipv4Address),
            ACPPropertyKey.subnetMask: .string(config.internet.subnetMask),
            ACPPropertyKey.routerAddress: .string(config.internet.routerAddress),
            ACPPropertyKey.dnsServers: .string(config.internet.dnsServers.joined(separator: ",")),
            ACPPropertyKey.domainName: .string(config.internet.domainName),
            ACPPropertyKey.ipv6Mode: .string(config.internet.ipv6Mode.rawValue),
            ACPPropertyKey.wirelessMode: .uint32(config.wireless.networkMode.rawValue),
            ACPPropertyKey.wirelessSSID: .string(config.wireless.ssid),
            ACPPropertyKey.wirelessSecurity: .string(config.wireless.securityMode.rawValue),
            ACPPropertyKey.wireless5GHzName: .string(config.wireless.separate5GHzNetworkName),
            ACPPropertyKey.wirelessGuestEnabled: .bool(config.wireless.guestNetworkEnabled),
            ACPPropertyKey.wirelessGuestSSID: .string(config.wireless.guestNetworkSSID),
            ACPPropertyKey.wirelessCountry: .string(config.wireless.countryCode),
            ACPPropertyKey.wirelessChannel24: .uint32(UInt32(config.wireless.channel24GHz ?? 0)),
            ACPPropertyKey.wirelessChannel5: .uint32(UInt32(config.wireless.channel5GHz ?? 0)),
            ACPPropertyKey.wirelessHidden: .bool(config.wireless.hiddenNetwork),
            ACPPropertyKey.routerMode: .uint32(config.network.routerMode.rawValue),
            ACPPropertyKey.dhcpStart: .string(config.network.dhcpRangeStart),
            ACPPropertyKey.dhcpEnd: .string(config.network.dhcpRangeEnd),
            ACPPropertyKey.dhcpLeaseMinutes: .uint32(UInt32(max(config.network.dhcpLeaseMinutes, 1))),
            ACPPropertyKey.natPMPEnabled: .bool(config.network.natPMPEnabled),
            ACPPropertyKey.igmpSnoopingEnabled: .bool(config.network.igmpSnoopingEnabled)
        ]

        if let pw = config.baseStation.newPassword, !pw.isEmpty {
            updates[ACPPropertyKey.baseStationPassword] = .string(pw.unsafeRawValue)
        }
        if let wiPW = config.wireless.passphrase, !wiPW.isEmpty {
            updates[ACPPropertyKey.wirelessPassphrase] = .string(wiPW.unsafeRawValue)
        }
        return updates
    }

    public func readCoreConfig(session: ACPSession) async throws -> CoreConfigurationSnapshot {
        let props = try await acpClient.readProperties(session: session)
        return Self.decodeCoreConfig(from: props)
    }

    public func validate(proposed: CoreConfigurationSnapshot) throws {
        try proposed.validate()
    }

    public func stageCoreUpdate(current: DeviceConfigurationSnapshot, proposed: CoreConfigurationSnapshot) async throws -> PendingChangeSet {
        let baseline = Self.decodeCoreConfig(from: current.properties)
        let baselineEncoded = Self.encodeCoreDictionary(from: baseline)
        let proposedEncoded = try Self.encodeCoreUpdates(from: proposed)
        var merged = current.properties
        for (key, value) in proposedEncoded {
            if baselineEncoded[key] != value {
                merged[key] = value
            }
        }
        return await safetyGuard.previewChanges(current: current, proposedProperties: merged, action: .applyConfiguration)
    }

    public func applyCoreUpdate(
        session: ACPSession,
        changeSet: PendingChangeSet,
        proposed: CoreConfigurationSnapshot,
        confirmationToken: String
    ) async throws -> CoreConfigurationSnapshot {
        let updates = try Self.encodeCoreUpdates(from: proposed)
        let changedKeys = Set(changeSet.diffs.map(\.fieldKey))
        let filtered = changedKeys.isEmpty ? updates : updates.filter { changedKeys.contains($0.key) }
        guard !filtered.isEmpty else {
            return proposed
        }
        try await acpClient.writeProperties(session: session, updates: filtered, confirmationToken: confirmationToken)
        return proposed
    }
}
