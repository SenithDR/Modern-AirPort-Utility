import Foundation

public protocol AirPlayService: Sendable {
    func readAirPlayConfig(session: ACPSession) async throws -> AirPlayConfiguration
    func stageAirPlayUpdate(current: DeviceConfigurationSnapshot, proposed: AirPlayConfiguration) async throws -> PendingChangeSet
    func applyAirPlayUpdate(session: ACPSession, changeSet: PendingChangeSet, proposed: AirPlayConfiguration, confirmationToken: String) async throws -> AirPlayConfiguration
}

public final class DefaultAirPlayService: AirPlayService, @unchecked Sendable {
    private let acpClient: ACPClient
    private let safetyGuard: SafetyGuard

    public init(acpClient: ACPClient, safetyGuard: SafetyGuard) {
        self.acpClient = acpClient
        self.safetyGuard = safetyGuard
    }

    public static func decodeAirPlayConfig(from properties: [String: ACPPropertyValue]) -> AirPlayConfiguration {
        let enabled: Bool
        if case let .bool(b) = properties[ACPPropertyKey.airPlayEnabled] {
            enabled = b
        } else {
            enabled = false
        }
        let speakerName: String
        if case let .string(s) = properties[ACPPropertyKey.airPlaySpeakerName] {
            speakerName = s
        } else {
            speakerName = ""
        }
        let hasPassword: Bool
        if case let .string(pw) = properties[ACPPropertyKey.airPlayPassword] {
            hasPassword = !pw.isEmpty
        } else {
            hasPassword = false
        }
        let allowWAN: Bool
        if case let .bool(b) = properties[ACPPropertyKey.airPlayOverWAN] {
            allowWAN = b
        } else {
            allowWAN = false
        }
        let homeKit: Bool
        if case let .bool(b) = properties[ACPPropertyKey.homeKitManaged] {
            homeKit = b
        } else {
            homeKit = false
        }
        return AirPlayConfiguration(
            isEnabled: enabled,
            speakerName: speakerName,
            hasPassword: hasPassword,
            allowOverWAN: allowWAN,
            isHomeKitManaged: homeKit
        )
    }

    public static func encodeAirPlayUpdates(from config: AirPlayConfiguration) throws -> [String: ACPPropertyValue] {
        try config.validate()
        var updates: [String: ACPPropertyValue] = [
            ACPPropertyKey.airPlayEnabled: .bool(config.isEnabled),
            ACPPropertyKey.airPlaySpeakerName: .string(config.speakerName.trimmingCharacters(in: .whitespacesAndNewlines)),
            ACPPropertyKey.airPlayOverWAN: .bool(config.allowOverWAN)
        ]
        if config.clearPassword {
            updates[ACPPropertyKey.airPlayPassword] = .string("")
        } else if let newPassword = config.newPassword, !newPassword.isEmpty {
            updates[ACPPropertyKey.airPlayPassword] = .string(newPassword.unsafeRawValue)
        }
        return updates
    }

    public func readAirPlayConfig(session: ACPSession) async throws -> AirPlayConfiguration {
        let props = try await acpClient.readProperties(session: session)
        return Self.decodeAirPlayConfig(from: props)
    }

    public func stageAirPlayUpdate(current: DeviceConfigurationSnapshot, proposed: AirPlayConfiguration) async throws -> PendingChangeSet {
        let encoded = try Self.encodeAirPlayUpdates(from: proposed)
        var merged = current.properties
        for (k, v) in encoded {
            merged[k] = v
        }
        return await safetyGuard.previewChanges(current: current, proposedProperties: merged, action: .applyConfiguration)
    }

    public func applyAirPlayUpdate(
        session: ACPSession,
        changeSet: PendingChangeSet,
        proposed: AirPlayConfiguration,
        confirmationToken: String
    ) async throws -> AirPlayConfiguration {
        let updates = try Self.encodeAirPlayUpdates(from: proposed)
        let changedKeys = Set(changeSet.diffs.map(\.fieldKey))
        let filtered = changedKeys.isEmpty ? updates : updates.filter { changedKeys.contains($0.key) }
        guard !filtered.isEmpty else {
            return proposed
        }
        try await acpClient.writeProperties(session: session, updates: filtered, confirmationToken: confirmationToken)
        return proposed
    }
}
