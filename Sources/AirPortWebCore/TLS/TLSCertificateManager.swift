import Foundation
import AirPortCore

#if canImport(Security)
import Security
#endif

#if canImport(CryptoKit)
import CryptoKit
#endif

public enum TLSCertificateMode: String, Sendable, Equatable, Codable, CaseIterable {
    case automaticSelfSigned
    case customPEM
    case customPKCS12

    public var displayName: String {
        switch self {
        case .automaticSelfSigned: return "Automatic Self-Signed"
        case .customPEM: return "Custom PEM Pair"
        case .customPKCS12: return "Custom PKCS#12 Bundle"
        }
    }
}

public enum TLSCertificateValidationState: Sendable, Equatable, Codable {
    case valid
    case invalid(reason: String)
    case missing(reason: String)

    public var isValid: Bool {
        if case .valid = self { return true }
        return false
    }
}

public struct TLSCertificateProfile: Sendable, Equatable, Codable {
    public var mode: TLSCertificateMode
    public var certificatePath: String?
    public var privateKeyPath: String?
    public var pkcs12Path: String?
    public var subjectSummary: String?
    public var expiresAt: Date?
    public var validationState: TLSCertificateValidationState

    public init(
        mode: TLSCertificateMode = .automaticSelfSigned,
        certificatePath: String? = nil,
        privateKeyPath: String? = nil,
        pkcs12Path: String? = nil,
        subjectSummary: String? = nil,
        expiresAt: Date? = nil,
        validationState: TLSCertificateValidationState = .valid
    ) {
        self.mode = mode
        self.certificatePath = certificatePath
        self.privateKeyPath = privateKeyPath
        self.pkcs12Path = pkcs12Path
        self.subjectSummary = subjectSummary
        self.expiresAt = expiresAt
        self.validationState = validationState
    }

    public static let automatic = TLSCertificateProfile(mode: .automaticSelfSigned)
}

public struct ValidatedTLSIdentity: @unchecked Sendable {
    public let subjectSummary: String
    public let expiresAt: Date
    public let isSelfSigned: Bool
    #if canImport(Security) && os(macOS)
    public let secIdentity: SecIdentity?
    #endif

    #if canImport(Security) && os(macOS)
    public init(subjectSummary: String, expiresAt: Date, isSelfSigned: Bool, secIdentity: SecIdentity?) {
        self.subjectSummary = subjectSummary
        self.expiresAt = expiresAt
        self.isSelfSigned = isSelfSigned
        self.secIdentity = secIdentity
    }
    #else
    public init(subjectSummary: String, expiresAt: Date, isSelfSigned: Bool) {
        self.subjectSummary = subjectSummary
        self.expiresAt = expiresAt
        self.isSelfSigned = isSelfSigned
    }
    #endif
}

public protocol TLSCertificateManaging: Sendable {
    func loadOrCreateAutomaticIdentity() throws -> ValidatedTLSIdentity
    func validatePEMPair(certificateURL: URL, privateKeyURL: URL) throws -> ValidatedTLSIdentity
    func validatePKCS12(bundleURL: URL, passphrase: SecretValue?) throws -> ValidatedTLSIdentity
}

public final class DefaultTLSCertificateManager: TLSCertificateManaging, @unchecked Sendable {
    private static let autoLabel = "com.tarmac.utility.webui.tls.auto"
    private static let customLabel = "com.tarmac.utility.webui.tls.custom"

    public init() {}

    public func loadOrCreateAutomaticIdentity() throws -> ValidatedTLSIdentity {
        #if canImport(Security) && canImport(CryptoKit) && os(macOS)
        if let existing = loadIdentityFromKeychain(label: Self.autoLabel) {
            var certRef: SecCertificate?
            if SecIdentityCopyCertificate(existing, &certRef) == errSecSuccess, let cert = certRef {
                let info = try inspectCertificate(cert)
                if info.expiresAt > Date().addingTimeInterval(86_400) {
                    return ValidatedTLSIdentity(
                        subjectSummary: info.subject,
                        expiresAt: info.expiresAt,
                        isSelfSigned: true,
                        secIdentity: existing
                    )
                }
            }
        }

        let localHost = Host.current().localizedName ?? "tarmac.local"
        let generated = try SelfSignedCertificateGenerator.generate(
            commonName: "Tarmac Local Web UI",
            dnsNames: ["localhost", localHost],
            ipAddresses: ["127.0.0.1"]
        )
        let identity = try storeAndCreateIdentity(
            certificateDER: generated.certificateDER,
            privateKeyPKCS8OrX963: generated.privateKeyX963,
            keyType: kSecAttrKeyTypeECSECPrimeRandom,
            keySizeInBits: 256,
            label: Self.autoLabel
        )
        return ValidatedTLSIdentity(
            subjectSummary: generated.subjectCommonName,
            expiresAt: generated.expiresAt,
            isSelfSigned: true,
            secIdentity: identity
        )
        #else
        throw UserFacingError.tlsInvalidFormat(reason: "Automatic TLS identity generation is supported on macOS.")
        #endif
    }

    public func validatePEMPair(certificateURL: URL, privateKeyURL: URL) throws -> ValidatedTLSIdentity {
        #if canImport(Security) && os(macOS)
        let certAccessed = certificateURL.startAccessingSecurityScopedResource()
        defer { if certAccessed { certificateURL.stopAccessingSecurityScopedResource() } }
        let keyAccessed = privateKeyURL.startAccessingSecurityScopedResource()
        defer { if keyAccessed { privateKeyURL.stopAccessingSecurityScopedResource() } }

        guard FileManager.default.isReadableFile(atPath: certificateURL.path) else {
            throw UserFacingError.tlsFileMissing(path: certificateURL.path)
        }
        guard FileManager.default.isReadableFile(atPath: privateKeyURL.path) else {
            throw UserFacingError.tlsFileMissing(path: privateKeyURL.path)
        }

        let certText = try String(contentsOf: certificateURL, encoding: .utf8)
        let keyText = try String(contentsOf: privateKeyURL, encoding: .utf8)

        if keyText.contains("ENCRYPTED") {
            throw UserFacingError.tlsInvalidFormat(reason: "Encrypted PEM private keys are not supported directly. Export an unencrypted PEM key or use a PKCS#12 (.p12) bundle.")
        }

        guard let certDER = Self.extractPEMBlock(from: certText, labels: ["CERTIFICATE"]) else {
            throw UserFacingError.tlsInvalidFormat(reason: "The selected certificate file is not a valid PEM X.509 certificate.")
        }
        guard let cert = SecCertificateCreateWithData(nil, certDER as CFData) else {
            throw UserFacingError.tlsInvalidFormat(reason: "The certificate data could not be parsed as a valid X.509 certificate.")
        }

        let info = try inspectCertificate(cert)
        if info.expiresAt <= Date() {
            throw UserFacingError.tlsCertificateExpired(expiredOn: Self.formatExpiry(info.expiresAt))
        }

        let (keyType, keySize, rawKeyData) = try parsePEMPrivateKey(keyText)
        let privateKeyAttrs: [String: Any] = [
            kSecAttrKeyType as String: keyType,
            kSecAttrKeyClass as String: kSecAttrKeyClassPrivate,
            kSecAttrKeySizeInBits as String: keySize
        ]
        var keyError: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateWithData(rawKeyData as CFData, privateKeyAttrs as CFDictionary, &keyError) else {
            throw UserFacingError.tlsInvalidFormat(reason: "The private key could not be loaded. Confirm it is a valid unencrypted RSA or EC PEM key.")
        }

        guard let certPubKey = SecCertificateCopyKey(cert),
              let derivedPubKey = SecKeyCopyPublicKey(privateKey),
              let certPubData = SecKeyCopyExternalRepresentation(certPubKey, nil) as Data?,
              let derivedPubData = SecKeyCopyExternalRepresentation(derivedPubKey, nil) as Data?,
              certPubData == derivedPubData else {
            throw UserFacingError.tlsKeyMismatch()
        }

        let identity = try storeAndCreateIdentity(
            certificateDER: certDER,
            privateKeyPKCS8OrX963: rawKeyData,
            keyType: keyType,
            keySizeInBits: keySize,
            label: Self.customLabel
        )
        return ValidatedTLSIdentity(
            subjectSummary: info.subject,
            expiresAt: info.expiresAt,
            isSelfSigned: false,
            secIdentity: identity
        )
        #else
        throw UserFacingError.tlsInvalidFormat(reason: "Custom TLS validation is supported on macOS.")
        #endif
    }

    public func validatePKCS12(bundleURL: URL, passphrase: SecretValue?) throws -> ValidatedTLSIdentity {
        #if canImport(Security) && os(macOS)
        let accessed = bundleURL.startAccessingSecurityScopedResource()
        defer { if accessed { bundleURL.stopAccessingSecurityScopedResource() } }

        guard FileManager.default.isReadableFile(atPath: bundleURL.path) else {
            throw UserFacingError.tlsFileMissing(path: bundleURL.path)
        }
        let data = try Data(contentsOf: bundleURL)
        guard !data.isEmpty else {
            throw UserFacingError.tlsInvalidFormat(reason: "The selected PKCS#12 file is empty.")
        }

        let options: [String: Any] = [
            kSecImportExportPassphrase as String: passphrase?.unsafeRawValue ?? ""
        ]
        var items: CFArray?
        let status = SecPKCS12Import(data as CFData, options as CFDictionary, &items)
        if status == errSecAuthFailed {
            throw UserFacingError.tlsInvalidPassphrase()
        }
        guard status == errSecSuccess,
              let array = items as? [[String: Any]],
              let first = array.first,
              let identityRef = first[kSecImportItemIdentity as String] else {
            throw UserFacingError.tlsInvalidFormat(reason: "The selected file could not be imported as a valid PKCS#12 (.p12/.pfx) certificate bundle.")
        }
        let identity = identityRef as! SecIdentity
        var certRef: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &certRef) == errSecSuccess, let cert = certRef else {
            throw UserFacingError.tlsInvalidFormat(reason: "The PKCS#12 bundle does not contain a readable certificate.")
        }
        let info = try inspectCertificate(cert)
        if info.expiresAt <= Date() {
            throw UserFacingError.tlsCertificateExpired(expiredOn: Self.formatExpiry(info.expiresAt))
        }
        return ValidatedTLSIdentity(
            subjectSummary: info.subject,
            expiresAt: info.expiresAt,
            isSelfSigned: false,
            secIdentity: identity
        )
        #else
        throw UserFacingError.tlsInvalidFormat(reason: "PKCS#12 validation is supported on macOS.")
        #endif
    }

    public static func extractPEMBlock(from text: String, labels: [String]) -> Data? {
        for label in labels {
            let begin = "-----BEGIN \(label)-----"
            let end = "-----END \(label)-----"
            guard let startRange = text.range(of: begin),
                  let endRange = text.range(of: end, range: startRange.upperBound..<text.endIndex) else {
                continue
            }
            let base64 = text[startRange.upperBound..<endRange.lowerBound]
                .filter { !$0.isWhitespace && !$0.isNewline }
            if let data = Data(base64Encoded: base64), !data.isEmpty {
                return data
            }
        }
        return nil
    }

    private static func formatExpiry(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    #if canImport(Security) && os(macOS)
    private func inspectCertificate(_ cert: SecCertificate) throws -> (subject: String, expiresAt: Date) {
        let subject = (SecCertificateCopySubjectSummary(cert) as String?) ?? "Unknown Certificate"
        let keys: [CFString] = [kSecOIDX509V1ValidityNotAfter]
        let dict = SecCertificateCopyValues(cert, keys as CFArray, nil) as? [CFString: Any]
        let entry = dict?[kSecOIDX509V1ValidityNotAfter] as? [CFString: Any]
        let value = entry?[kSecPropertyKeyValue]
        let expiresAt: Date
        if let date = value as? Date {
            expiresAt = date
        } else if let seconds = value as? TimeInterval {
            expiresAt = Date(timeIntervalSinceReferenceDate: seconds)
        } else if let num = value as? NSNumber {
            expiresAt = Date(timeIntervalSinceReferenceDate: num.doubleValue)
        } else {
            throw UserFacingError.tlsInvalidFormat(reason: "Unable to read expiration date from the selected TLS certificate.")
        }
        return (subject: subject, expiresAt: expiresAt)
    }

    private func parsePEMPrivateKey(_ text: String) throws -> (keyType: CFString, keySize: Int, rawData: Data) {
        if let rsa = Self.extractPEMBlock(from: text, labels: ["RSA PRIVATE KEY"]) {
            return (kSecAttrKeyTypeRSA, 2048, rsa)
        }
        if let ec = Self.extractPEMBlock(from: text, labels: ["EC PRIVATE KEY"]) {
            if let raw = Self.extractECX963FromSEC1(ec) {
                return (kSecAttrKeyTypeECSECPrimeRandom, 256, raw)
            }
            return (kSecAttrKeyTypeECSECPrimeRandom, 256, ec)
        }
        if let pkcs8 = Self.extractPEMBlock(from: text, labels: ["PRIVATE KEY"]) {
            if let (innerType, raw) = Self.unwrapPKCS8(pkcs8) {
                return (innerType, innerType == kSecAttrKeyTypeRSA ? 2048 : 256, raw)
            }
            throw UserFacingError.tlsInvalidFormat(reason: "Unsupported PKCS#8 private key format. Use an RSA or P-256 EC private key.")
        }
        throw UserFacingError.tlsInvalidFormat(reason: "The selected private key file is not a valid PEM private key.")
    }

    private static func unwrapPKCS8(_ der: Data) -> (CFString, Data)? {
        // Minimal ASN.1 walker for PrivateKeyInfo ::= SEQUENCE { version, algID, privateKey OCTET STRING }
        let bytes = [UInt8](der)
        guard let outer = readTLV(bytes, at: 0), outer.tag == 0x30 else { return nil }
        guard let ver = readTLV(bytes, at: outer.valueStart) else { return nil }
        guard let alg = readTLV(bytes, at: ver.nextOffset), alg.tag == 0x30 else { return nil }
        guard let privOctet = readTLV(bytes, at: alg.nextOffset), privOctet.tag == 0x04 else { return nil }
        let algBytes = Array(bytes[alg.valueStart..<alg.nextOffset])
        let innerBytes = Data(bytes[privOctet.valueStart..<privOctet.nextOffset])
        // OID for rsaEncryption: 2a 86 48 86 f7 0d 01 01 01
        let rsaOID: [UInt8] = [0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01]
        if containsSubsequence(algBytes, rsaOID) {
            return (kSecAttrKeyTypeRSA, innerBytes)
        }
        // OID for id-ecPublicKey: 2a 86 48 ce 3d 02 01
        let ecOID: [UInt8] = [0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01]
        if containsSubsequence(algBytes, ecOID) {
            if let x963 = extractECX963FromSEC1(innerBytes) {
                return (kSecAttrKeyTypeECSECPrimeRandom, x963)
            }
            return (kSecAttrKeyTypeECSECPrimeRandom, innerBytes)
        }
        return nil
    }

    private static func extractECX963FromSEC1(_ sec1: Data) -> Data? {
        // SEC1 ECPrivateKey ::= SEQUENCE { version(1), privateKey OCTET STRING, [0] params, [1] publicKey BIT STRING }
        let bytes = [UInt8](sec1)
        guard let seq = readTLV(bytes, at: 0), seq.tag == 0x30 else { return nil }
        guard let ver = readTLV(bytes, at: seq.valueStart) else { return nil }
        guard let priv = readTLV(bytes, at: ver.nextOffset), priv.tag == 0x04 else { return nil }
        let dBytes = Data(bytes[priv.valueStart..<priv.nextOffset])
        var cursor = priv.nextOffset
        while cursor < seq.nextOffset {
            guard let field = readTLV(bytes, at: cursor) else { break }
            if field.tag == 0xA1,
               let bitStr = readTLV(bytes, at: field.valueStart),
               bitStr.tag == 0x03,
               bitStr.valueStart + 1 < bitStr.nextOffset {
                let pub = Data(bytes[(bitStr.valueStart + 1)..<bitStr.nextOffset])
                return pub + dBytes
            }
            cursor = field.nextOffset
        }
        return nil
    }

    private static func readTLV(_ bytes: [UInt8], at offset: Int) -> (tag: UInt8, valueStart: Int, nextOffset: Int)? {
        guard offset + 2 <= bytes.count else { return nil }
        let tag = bytes[offset]
        let lenByte = bytes[offset + 1]
        if lenByte < 0x80 {
            let start = offset + 2
            let end = start + Int(lenByte)
            guard end <= bytes.count else { return nil }
            return (tag, start, end)
        }
        let numBytes = Int(lenByte & 0x7F)
        guard numBytes > 0 && numBytes <= 4 && offset + 2 + numBytes <= bytes.count else { return nil }
        var len = 0
        for i in 0..<numBytes {
            len = (len << 8) | Int(bytes[offset + 2 + i])
        }
        let start = offset + 2 + numBytes
        let end = start + len
        guard end <= bytes.count else { return nil }
        return (tag, start, end)
    }

    private static func containsSubsequence(_ haystack: [UInt8], _ needle: [UInt8]) -> Bool {
        guard !needle.isEmpty, haystack.count >= needle.count else { return false }
        for i in 0...(haystack.count - needle.count) {
            if Array(haystack[i..<(i + needle.count)]) == needle {
                return true
            }
        }
        return false
    }

    private func loadIdentityFromKeychain(label: String) -> SecIdentity? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassIdentity,
            kSecAttrLabel as String: label,
            kSecReturnRef as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &ref)
        guard status == errSecSuccess, let ref else { return nil }
        return (ref as! SecIdentity)
    }

    private func storeAndCreateIdentity(
        certificateDER: Data,
        privateKeyPKCS8OrX963: Data,
        keyType: CFString,
        keySizeInBits: Int,
        label: String
    ) throws -> SecIdentity {
        guard let cert = SecCertificateCreateWithData(nil, certificateDER as CFData) else {
            throw UserFacingError.tlsInvalidFormat(reason: "Unable to create certificate object for TLS server.")
        }
        let keyAttrs: [String: Any] = [
            kSecAttrKeyType as String: keyType,
            kSecAttrKeyClass as String: kSecAttrKeyClassPrivate,
            kSecAttrKeySizeInBits as String: keySizeInBits
        ]
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(privateKeyPKCS8OrX963 as CFData, keyAttrs as CFDictionary, &error) else {
            throw UserFacingError.tlsInvalidFormat(reason: "Unable to create private key object for TLS server.")
        }

        // Remove previous items with the same label so identity lookup always matches the latest pair.
        SecItemDelete([kSecClass as String: kSecClassCertificate, kSecAttrLabel as String: label] as CFDictionary)
        SecItemDelete([kSecClass as String: kSecClassKey, kSecAttrLabel as String: label] as CFDictionary)

        let addCertQuery: [String: Any] = [
            kSecClass as String: kSecClassCertificate,
            kSecValueRef as String: cert,
            kSecAttrLabel as String: label
        ]
        let addKeyQuery: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecValueRef as String: key,
            kSecAttrLabel as String: label
        ]
        let certStatus = SecItemAdd(addCertQuery as CFDictionary, nil)
        let keyStatus = SecItemAdd(addKeyQuery as CFDictionary, nil)
        guard certStatus == errSecSuccess || certStatus == errSecDuplicateItem else {
            throw UserFacingError.unexpected(operation: "storing the TLS certificate in Keychain (OSStatus \(certStatus))")
        }
        guard keyStatus == errSecSuccess || keyStatus == errSecDuplicateItem else {
            throw UserFacingError.unexpected(operation: "storing the TLS private key in Keychain (OSStatus \(keyStatus))")
        }
        guard let identity = loadIdentityFromKeychain(label: label) else {
            throw UserFacingError.unexpected(operation: "loading the TLS identity from Keychain")
        }
        return identity
    }
    #endif
}
