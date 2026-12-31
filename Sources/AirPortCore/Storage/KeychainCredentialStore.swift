import Foundation

#if canImport(Security)
import Security

/// macOS Keychain-backed credential store using public Security.framework APIs.
/// Passwords are stored strictly on user opt-in per device.
public final class KeychainCredentialStore: CredentialStore, @unchecked Sendable {
    private let service: String
    private let legacyService: String?

    public init(service: String = "com.tarmac.utility", legacyService: String? = "com.airportexpress.utility") {
        self.service = service
        self.legacyService = legacyService
    }

    private func account(deviceId: String, kind: CredentialKind) -> String {
        "\(kind.rawValue)::\(deviceId)"
    }

    public func save(password: SecretValue, forDevice deviceId: String, kind: CredentialKind) throws {
        let acct = account(deviceId: deviceId, kind: kind)
        let data = Data(password.unsafeRawValue.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: acct
        ]

        let existingStatus = SecItemCopyMatching(query as CFDictionary, nil)
        if existingStatus == errSecSuccess {
            let attributesToUpdate: [String: Any] = [kSecValueData as String: data]
            let status = SecItemUpdate(query as CFDictionary, attributesToUpdate as CFDictionary)
            guard status == errSecSuccess else {
                throw UserFacingError.unexpected(operation: "saving the password to Keychain (OSStatus \(status))")
            }
        } else {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            let status = SecItemAdd(addQuery as CFDictionary, nil)
            guard status == errSecSuccess else {
                throw UserFacingError.unexpected(operation: "saving the password to Keychain (OSStatus \(status))")
            }
        }
    }

    private func loadFromService(_ targetService: String, deviceId: String, kind: CredentialKind) throws -> SecretValue? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: targetService,
            kSecAttrAccount as String: account(deviceId: deviceId, kind: kind),
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = item as? Data, let value = String(data: data, encoding: .utf8) else {
            throw UserFacingError.unexpected(operation: "reading the saved password from Keychain (OSStatus \(status))")
        }
        return SecretValue(value)
    }

    public func load(forDevice deviceId: String, kind: CredentialKind) throws -> SecretValue? {
        if let value = try loadFromService(service, deviceId: deviceId, kind: kind) {
            return value
        }
        if let legacyService, legacyService != service {
            return try loadFromService(legacyService, deviceId: deviceId, kind: kind)
        }
        return nil
    }

    public func delete(forDevice deviceId: String, kind: CredentialKind) throws {
        var services = [service]
        if let legacyService, legacyService != service {
            services.append(legacyService)
        }
        for targetService in services {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: targetService,
                kSecAttrAccount as String: account(deviceId: deviceId, kind: kind)
            ]
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw UserFacingError.unexpected(operation: "removing the saved password from Keychain (OSStatus \(status))")
            }
        }
    }
}
#endif
