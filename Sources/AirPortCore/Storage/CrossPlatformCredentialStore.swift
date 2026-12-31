import Foundation

/// Cross-platform credential store factory selecting the native OS secret store when available
/// and safely falling back to session-only in-memory storage.
public enum CredentialStoreFactory {
    public static func makeDefault(persistToOSStore: Bool) -> CredentialStore {
        guard persistToOSStore else {
            return InMemoryCredentialStore()
        }
        #if canImport(Security)
        return KeychainCredentialStore()
        #elseif os(Linux)
        return LinuxSecretServiceCredentialStore()
        #elseif os(Windows)
        return WindowsCredentialManagerStore()
        #else
        return InMemoryCredentialStore()
        #endif
    }
}

/// Placeholder adapter for Linux Secret Service (libsecret) falling back safely to session memory.
public final class LinuxSecretServiceCredentialStore: CredentialStore, @unchecked Sendable {
    private let fallback = InMemoryCredentialStore()

    public init() {}

    public func save(password: SecretValue, forDevice deviceId: String, kind: CredentialKind) throws {
        try fallback.save(password: password, forDevice: deviceId, kind: kind)
    }

    public func load(forDevice deviceId: String, kind: CredentialKind) throws -> SecretValue? {
        try fallback.load(forDevice: deviceId, kind: kind)
    }

    public func delete(forDevice deviceId: String, kind: CredentialKind) throws {
        try fallback.delete(forDevice: deviceId, kind: kind)
    }
}

/// Placeholder adapter for Windows Credential Manager falling back safely to session memory.
public final class WindowsCredentialManagerStore: CredentialStore, @unchecked Sendable {
    private let fallback = InMemoryCredentialStore()

    public init() {}

    public func save(password: SecretValue, forDevice deviceId: String, kind: CredentialKind) throws {
        try fallback.save(password: password, forDevice: deviceId, kind: kind)
    }

    public func load(forDevice deviceId: String, kind: CredentialKind) throws -> SecretValue? {
        try fallback.load(forDevice: deviceId, kind: kind)
    }

    public func delete(forDevice deviceId: String, kind: CredentialKind) throws {
        try fallback.delete(forDevice: deviceId, kind: kind)
    }
}
