import Foundation
import Testing
@testable import AirPortCore
@testable import AirPortWebCore

@Suite("TLS Certificate Manager Tests")
struct TLSCertificateManagerTests {
    @Test("Self-signed generator produces valid PEM cert and matching PKCS#8 key")
    func selfSignedGenerationAndPEMExtraction() throws {
        let generated = try SelfSignedCertificateGenerator.generate(
            commonName: "Tarmac Test Cert",
            dnsNames: ["localhost"],
            ipAddresses: ["127.0.0.1"],
            validityDays: 30
        )
        #expect(!generated.certificateDER.isEmpty)
        #expect(!generated.privateKeyPKCS8DER.isEmpty)
        #expect(generated.expiresAt > Date())

        let certPEM = SelfSignedCertificateGenerator.pemEncode(der: generated.certificateDER, label: "CERTIFICATE")
        let keyPEM = SelfSignedCertificateGenerator.pemEncode(der: generated.privateKeyPKCS8DER, label: "PRIVATE KEY")
        let extractedCert = DefaultTLSCertificateManager.extractPEMBlock(from: certPEM, labels: ["CERTIFICATE"])
        let extractedKey = DefaultTLSCertificateManager.extractPEMBlock(from: keyPEM, labels: ["PRIVATE KEY"])
        #expect(extractedCert == generated.certificateDER)
        #expect(extractedKey == generated.privateKeyPKCS8DER)
    }

    @Test("Rejects missing, malformed, encrypted PEM, and corrupt PKCS#12 files")
    func rejectsInvalidCustomCertificates() throws {
        let manager = DefaultTLSCertificateManager()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("tarmac-tls-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Missing file
        do {
            _ = try manager.validatePEMPair(
                certificateURL: tempDir.appendingPathComponent("missing.crt"),
                privateKeyURL: tempDir.appendingPathComponent("missing.key")
            )
            Issue.record("Expected TLS_FILE_MISSING")
        } catch let err as UserFacingError {
            #expect(err.code == "TLS_FILE_MISSING")
        }

        // Malformed PEM
        let badCert = tempDir.appendingPathComponent("bad.crt")
        let badKey = tempDir.appendingPathComponent("bad.key")
        try "not a certificate".write(to: badCert, atomically: true, encoding: .utf8)
        try "not a key".write(to: badKey, atomically: true, encoding: .utf8)
        do {
            _ = try manager.validatePEMPair(certificateURL: badCert, privateKeyURL: badKey)
            Issue.record("Expected TLS_INVALID_FORMAT")
        } catch let err as UserFacingError {
            #expect(err.code == "TLS_INVALID_FORMAT")
        }

        // Encrypted PEM key rejected with clear message
        let encryptedKey = tempDir.appendingPathComponent("enc.key")
        try "-----BEGIN ENCRYPTED PRIVATE KEY-----\nAAAA\n-----END ENCRYPTED PRIVATE KEY-----\n".write(to: encryptedKey, atomically: true, encoding: .utf8)
        do {
            _ = try manager.validatePEMPair(certificateURL: badCert, privateKeyURL: encryptedKey)
            Issue.record("Expected TLS_INVALID_FORMAT for encrypted PEM")
        } catch let err as UserFacingError {
            #expect(err.code == "TLS_INVALID_FORMAT")
        }

        // Corrupt PKCS#12 bundle
        let badP12 = tempDir.appendingPathComponent("bad.p12")
        try Data("not-a-p12-bundle".utf8).write(to: badP12)
        do {
            _ = try manager.validatePKCS12(bundleURL: badP12, passphrase: SecretValue("super-secret"))
            Issue.record("Expected TLS_INVALID_FORMAT for corrupt PKCS#12")
        } catch let err as UserFacingError {
            #expect(err.code == "TLS_INVALID_FORMAT")
            #expect(!err.userMessage.contains("super-secret"))
        }
    }
}
