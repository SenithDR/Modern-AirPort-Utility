import Foundation

/// Wrapper for sensitive values (passwords, passphrases, community strings, tokens).
/// Prevents accidental plaintext leakage via logs, string interpolation, or debug descriptions.
public struct SecretValue: Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible {
    private let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    /// Exposes the underlying secret strictly for protocol authentication or OS credential storage.
    public var unsafeRawValue: String {
        rawValue
    }

    public var isEmpty: Bool {
        rawValue.isEmpty
    }

    public var description: String {
        "[REDACTED]"
    }

    public var debugDescription: String {
        "[REDACTED]"
    }
}

/// Concise, plain-language, emoji-free error presented to end users.
/// Technical details are written exclusively to the redacted backend ErrorLogStore.
public struct UserFacingError: Error, Sendable, Equatable, Codable {
    public let code: String
    public let userTitle: String
    public let userMessage: String
    public let nextStep: String

    public init(code: String, userTitle: String, userMessage: String, nextStep: String) {
        self.code = code
        self.userTitle = userTitle
        self.userMessage = userMessage
        self.nextStep = nextStep
    }

    public static func invalidPassword() -> UserFacingError {
        UserFacingError(
            code: "AUTH_INVALID_PASSWORD",
            userTitle: "Password Not Accepted",
            userMessage: "The base station password was not accepted.",
            nextStep: "Verify the password and try connecting again."
        )
    }

    public static func deviceUnreachable(host: String) -> UserFacingError {
        UserFacingError(
            code: "DEVICE_UNREACHABLE",
            userTitle: "Device Unreachable",
            userMessage: "Unable to reach the AirPort base station at \(host).",
            nextStep: "Confirm the device is powered on and connected to this network, then retry."
        )
    }

    public static func connectionTimedOut() -> UserFacingError {
        UserFacingError(
            code: "CONNECTION_TIMEOUT",
            userTitle: "Connection Timed Out",
            userMessage: "The base station did not respond in time.",
            nextStep: "Wait a moment and try again. If the issue persists, restart the device."
        )
    }

    public static func unsupportedLegacyModel(model: String, firmware: String) -> UserFacingError {
        UserFacingError(
            code: "UNSUPPORTED_LEGACY_MODEL",
            userTitle: "Unsupported Base Station",
            userMessage: "This base station (\(model), firmware \(firmware)) uses an older management protocol that is not supported.",
            nextStep: "Use a base station running AirPort firmware 7.x or newer."
        )
    }

    public static func concurrentEditConflict() -> UserFacingError {
        UserFacingError(
            code: "CONCURRENT_EDIT_CONFLICT",
            userTitle: "Settings Changed Elsewhere",
            userMessage: "This base station was updated by another session since you opened it.",
            nextStep: "Refresh the device settings, review the latest values, and apply your changes again."
        )
    }

    public static func invalidConfirmationToken() -> UserFacingError {
        UserFacingError(
            code: "CONFIRMATION_REQUIRED",
            userTitle: "Confirmation Required",
            userMessage: "This action could not proceed because the confirmation step expired or was already used.",
            nextStep: "Review the pending changes again and confirm before applying."
        )
    }

    public static func invalidInput(field: String, reason: String) -> UserFacingError {
        UserFacingError(
            code: "INVALID_INPUT",
            userTitle: "Invalid Setting",
            userMessage: "\(field): \(reason)",
            nextStep: "Update the value and review your changes again."
        )
    }

    public static func firmwareVerificationFailed(reason: String) -> UserFacingError {
        UserFacingError(
            code: "FIRMWARE_VERIFICATION_FAILED",
            userTitle: "Firmware Check Failed",
            userMessage: reason,
            nextStep: "Select a valid firmware file that matches this base station model before attempting an update."
        )
    }

    public static func unexpected(operation: String) -> UserFacingError {
        UserFacingError(
            code: "UNEXPECTED_ERROR",
            userTitle: "Operation Failed",
            userMessage: "Unable to complete \(operation).",
            nextStep: "Try the operation again. If it continues to fail, inspect the redacted error log."
        )
    }
}
