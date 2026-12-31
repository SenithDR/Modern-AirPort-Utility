import Foundation

public struct AirPlayConfiguration: Sendable, Equatable {
    public var isEnabled: Bool
    public var speakerName: String
    public var hasPassword: Bool
    public var newPassword: SecretValue?
    public var clearPassword: Bool
    public var allowOverWAN: Bool
    public var isHomeKitManaged: Bool

    public init(
        isEnabled: Bool,
        speakerName: String,
        hasPassword: Bool = false,
        newPassword: SecretValue? = nil,
        clearPassword: Bool = false,
        allowOverWAN: Bool = false,
        isHomeKitManaged: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.speakerName = speakerName
        self.hasPassword = hasPassword
        self.newPassword = newPassword
        self.clearPassword = clearPassword
        self.allowOverWAN = allowOverWAN
        self.isHomeKitManaged = isHomeKitManaged
    }

    public func validate() throws {
        let trimmed = speakerName.trimmingCharacters(in: .whitespacesAndNewlines)
        if isEnabled && trimmed.isEmpty {
            throw UserFacingError.invalidInput(field: "AirPlay Speaker Name", reason: "Enter a speaker name when AirPlay is enabled.")
        }
        if trimmed.count > 63 {
            throw UserFacingError.invalidInput(field: "AirPlay Speaker Name", reason: "Speaker name must be 63 characters or fewer.")
        }
        if let newPassword, !newPassword.isEmpty && newPassword.unsafeRawValue.count < 4 {
            throw UserFacingError.invalidInput(field: "AirPlay Speaker Password", reason: "Use at least 4 characters for the speaker password.")
        }
    }
}

public struct AirPlayEndpointDiagnostics: Sendable, Equatable, Codable {
    public let advertisedSpeakerName: String?
    public let serviceReachable: Bool
    public let protocolVersion: String?
    public let sourceVersion: String?
    public let firmwareBuild: String?
    public let raopIdentifier: String?
    public let accessControlSummary: String
    public let lastCheckedAt: Date

    public init(
        advertisedSpeakerName: String?,
        serviceReachable: Bool,
        protocolVersion: String? = nil,
        sourceVersion: String? = nil,
        firmwareBuild: String? = nil,
        raopIdentifier: String? = nil,
        accessControlSummary: String,
        lastCheckedAt: Date = Date()
    ) {
        self.advertisedSpeakerName = advertisedSpeakerName
        self.serviceReachable = serviceReachable
        self.protocolVersion = protocolVersion
        self.sourceVersion = sourceVersion
        self.firmwareBuild = firmwareBuild
        self.raopIdentifier = raopIdentifier
        self.accessControlSummary = accessControlSummary
        self.lastCheckedAt = lastCheckedAt
    }
}
