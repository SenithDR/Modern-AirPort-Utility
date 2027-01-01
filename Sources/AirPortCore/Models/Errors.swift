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

    public static func webUIPortInUse(port: UInt16) -> UserFacingError {
        UserFacingError(
            code: "WEBUI_PORT_IN_USE",
            userTitle: "Web UI Port Already in Use",
            userMessage: "Port \(port) is currently used by another app or service.",
            nextStep: "Choose another port between 1024 and 65535 in Settings and try starting the Web UI again."
        )
    }

    public static func webUIPasswordRequired() -> UserFacingError {
        UserFacingError(
            code: "WEBUI_PASSWORD_REQUIRED",
            userTitle: "Web UI Password Required",
            userMessage: "Set an access password before starting the embedded Web UI.",
            nextStep: "Enter and save a Web UI password in Settings, then enable the server."
        )
    }

    public static func tlsFileMissing(path: String) -> UserFacingError {
        let name = URL(fileURLWithPath: path).lastPathComponent
        return UserFacingError(
            code: "TLS_FILE_MISSING",
            userTitle: "Certificate File Missing",
            userMessage: "The selected TLS file (\(name)) could not be found or read.",
            nextStep: "Select a valid certificate file or revert to the automatic self-signed certificate."
        )
    }

    public static func tlsInvalidFormat(reason: String) -> UserFacingError {
        UserFacingError(
            code: "TLS_INVALID_FORMAT",
            userTitle: "Invalid TLS Certificate",
            userMessage: reason,
            nextStep: "Provide a valid PEM certificate/key pair or PKCS#12 (.p12/.pfx) bundle, or revert to the automatic certificate."
        )
    }

    public static func tlsInvalidPassphrase() -> UserFacingError {
        UserFacingError(
            code: "TLS_INVALID_PASSPHRASE",
            userTitle: "Incorrect Certificate Passphrase",
            userMessage: "The passphrase for the selected PKCS#12 certificate bundle was not accepted.",
            nextStep: "Verify the import passphrase and try again."
        )
    }

    public static func tlsKeyMismatch() -> UserFacingError {
        UserFacingError(
            code: "TLS_KEY_MISMATCH",
            userTitle: "Certificate and Key Do Not Match",
            userMessage: "The selected private key does not match the selected TLS certificate.",
            nextStep: "Choose the matching private key for this certificate and try again."
        )
    }

    public static func tlsCertificateExpired(expiredOn: String) -> UserFacingError {
        UserFacingError(
            code: "TLS_CERTIFICATE_EXPIRED",
            userTitle: "TLS Certificate Expired",
            userMessage: "The selected TLS certificate expired on \(expiredOn).",
            nextStep: "Select a current certificate or revert to the automatic self-signed certificate."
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
