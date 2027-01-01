import Foundation

public enum CredentialKind: String, Sendable, Codable {
    case baseStation
    case airPlay
    case webUIAdmin
}

public extension CredentialKind {
    static let webUIAccountID = "local-webui-admin"
}

public protocol CredentialStore: Sendable {
    func save(password: SecretValue, forDevice deviceId: String, kind: CredentialKind) throws
    func load(forDevice deviceId: String, kind: CredentialKind) throws -> SecretValue?
    func delete(forDevice deviceId: String, kind: CredentialKind) throws
}

/// Thread-safe session-only credential store used when the user does not opt into OS persistence.
public final class InMemoryCredentialStore: CredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: SecretValue] = [:]

    public init() {}

    private func key(deviceId: String, kind: CredentialKind) -> String {
        "\(kind.rawValue)::\(deviceId)"
    }

    public func save(password: SecretValue, forDevice deviceId: String, kind: CredentialKind) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[key(deviceId: deviceId, kind: kind)] = password
    }

    public func load(forDevice deviceId: String, kind: CredentialKind) throws -> SecretValue? {
        lock.lock()
        defer { lock.unlock() }
        return storage[key(deviceId: deviceId, kind: kind)]
    }

    public func delete(forDevice deviceId: String, kind: CredentialKind) throws {
        lock.lock()
        defer { lock.unlock() }
        storage.removeValue(forKey: key(deviceId: deviceId, kind: kind))
    }
}
