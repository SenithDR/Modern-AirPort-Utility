import Foundation
#if canImport(CryptoKit)
import CryptoKit

/// Clean-room pure-Swift ASN.1 DER generator for self-signed X.509 v3 TLS certificates using P-256 (ECDSA-SHA256).
public enum SelfSignedCertificateGenerator {
    public struct GeneratedCertificate: Sendable {
        public let certificateDER: Data
        public let privateKeyX963: Data
        public let privateKeyPKCS8DER: Data
        public let subjectCommonName: String
        public let expiresAt: Date
    }

    public static func generate(
        commonName: String = "Tarmac Local Web UI",
        dnsNames: [String] = ["localhost"],
        ipAddresses: [String] = ["127.0.0.1"],
        validityDays: Int = 397,
        now: Date = Date()
    ) throws -> GeneratedCertificate {
        let key = P256.Signing.PrivateKey()
        let expiresAt = now.addingTimeInterval(TimeInterval(validityDays * 86_400))

        // Serial number (16 random bytes, positive integer with MSB cleared)
        var serialBytes = [UInt8](repeating: 0, count: 16)
        for i in 0..<serialBytes.count {
            serialBytes[i] = UInt8.random(in: 0...255)
        }
        serialBytes[0] &= 0x7F
        if serialBytes[0] == 0 { serialBytes[0] = 0x01 }

        // AlgorithmIdentifier for ecdsa-with-SHA256 (1.2.840.10045.4.3.2)
        let ecdsaSHA256AlgID = DER.sequence(DER.oid([1, 2, 840, 10045, 4, 3, 2]))

        // Name: CN=<commonName> (OID 2.5.4.3)
        let cnAttr = DER.sequence(
            DER.oid([2, 5, 4, 3]) + DER.utf8String(commonName)
        )
        let rdn = DER.set(cnAttr)
        let name = DER.sequence(rdn)

        // Validity
        let validity = DER.sequence(
            DER.utcTime(now.addingTimeInterval(-300)) + DER.utcTime(expiresAt)
        )

        // SubjectPublicKeyInfo for P-256 (id-ecPublicKey 1.2.840.10045.2.1, prime256v1 1.2.840.10045.3.1.7)
        let ecAlgID = DER.sequence(
            DER.oid([1, 2, 840, 10045, 2, 1]) + DER.oid([1, 2, 840, 10045, 3, 1, 7])
        )
        let spki = DER.sequence(ecAlgID + DER.bitString(key.publicKey.x963Representation))

        // Extensions: basicConstraints, keyUsage, extKeyUsage (serverAuth), subjectAltName
        var extensionsBody = Data()

        // Basic Constraints (2.5.29.19), critical, CA:FALSE
        let bcValue = DER.sequence(Data())
        extensionsBody += DER.sequence(
            DER.oid([2, 5, 29, 19]) + DER.boolean(true) + DER.octetString(bcValue)
        )

        // Key Usage (2.5.29.15), critical, digitalSignature (bit 0)
        let kuValue = DER.bitString(Data([0x80]), unusedBits: 7)
        extensionsBody += DER.sequence(
            DER.oid([2, 5, 29, 15]) + DER.boolean(true) + DER.octetString(kuValue)
        )

        // Extended Key Usage (2.5.29.37), serverAuth (1.3.6.1.5.5.7.3.1)
        let ekuValue = DER.sequence(DER.oid([1, 3, 6, 1, 5, 5, 7, 3, 1]))
        extensionsBody += DER.sequence(
            DER.oid([2, 5, 29, 37]) + DER.octetString(ekuValue)
        )

        // Subject Alternative Name (2.5.29.17)
        var sanEntries = Data()
        for dns in dnsNames where !dns.isEmpty {
            sanEntries += DER.tag(0x82, Data(dns.utf8))
        }
        for ip in ipAddresses {
            if let octets = parseIPv4(ip) {
                sanEntries += DER.tag(0x87, Data(octets))
            }
        }
        if !sanEntries.isEmpty {
            extensionsBody += DER.sequence(
                DER.oid([2, 5, 29, 17]) + DER.octetString(DER.sequence(sanEntries))
            )
        }

        let extensions = DER.tag(0xA3, DER.sequence(extensionsBody))

        // TBSCertificate
        let version = DER.tag(0xA0, DER.integer(Data([0x02]))) // v3
        let tbs = DER.sequence(
            version +
            DER.integer(Data(serialBytes)) +
            ecdsaSHA256AlgID +
            name + // issuer
            validity +
            name + // subject
            spki +
            extensions
        )

        let signature = try key.signature(for: tbs)
        let certDER = DER.sequence(
            tbs +
            ecdsaSHA256AlgID +
            DER.bitString(signature.derRepresentation)
        )

        // PKCS#8 PrivateKeyInfo (for PEM export/testing if needed)
        let sec1 = DER.sequence(
            DER.integer(Data([0x01])) +
            DER.octetString(key.rawRepresentation) +
            DER.tag(0xA1, DER.bitString(key.publicKey.x963Representation))
        )
        let pkcs8 = DER.sequence(
            DER.integer(Data([0x00])) +
            ecAlgID +
            DER.octetString(sec1)
        )

        return GeneratedCertificate(
            certificateDER: certDER,
            privateKeyX963: key.x963Representation,
            privateKeyPKCS8DER: pkcs8,
            subjectCommonName: commonName,
            expiresAt: expiresAt
        )
    }

    public static func pemEncode(der: Data, label: String) -> String {
        let base64 = der.base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed])
        return "-----BEGIN \(label)-----\n\(base64)\n-----END \(label)-----\n"
    }

    private static func parseIPv4(_ address: String) -> [UInt8]? {
        let parts = address.split(separator: ".")
        guard parts.count == 4 else { return nil }
        var octets: [UInt8] = []
        for p in parts {
            guard let v = UInt8(p) else { return nil }
            octets.append(v)
        }
        return octets
    }
}

private enum DER {
    static func length(_ count: Int) -> Data {
        if count < 0x80 {
            return Data([UInt8(count)])
        }
        var value = count
        var bytes: [UInt8] = []
        while value > 0 {
            bytes.insert(UInt8(value & 0xFF), at: 0)
            value >>= 8
        }
        return Data([0x80 | UInt8(bytes.count)] + bytes)
    }

    static func tag(_ tagByte: UInt8, _ content: Data) -> Data {
        var out = Data([tagByte])
        out += length(content.count)
        out += content
        return out
    }

    static func sequence(_ content: Data) -> Data { tag(0x30, content) }
    static func set(_ content: Data) -> Data { tag(0x31, content) }
    static func octetString(_ content: Data) -> Data { tag(0x04, content) }
    static func utf8String(_ string: String) -> Data { tag(0x0C, Data(string.utf8)) }
    static func boolean(_ value: Bool) -> Data { tag(0x01, Data([value ? 0xFF : 0x00])) }

    static func integer(_ bytes: Data) -> Data {
        var trimmed = [UInt8](bytes)
        while trimmed.count > 1 && trimmed[0] == 0x00 && (trimmed[1] & 0x80) == 0 {
            trimmed.removeFirst()
        }
        if let first = trimmed.first, (first & 0x80) != 0 {
            trimmed.insert(0x00, at: 0)
        }
        return tag(0x02, Data(trimmed))
    }

    static func bitString(_ content: Data, unusedBits: UInt8 = 0) -> Data {
        var body = Data([unusedBits])
        body += content
        return tag(0x03, body)
    }

    static func oid(_ components: [Int]) -> Data {
        guard components.count >= 2 else { return Data() }
        var bytes: [UInt8] = [UInt8(components[0] * 40 + components[1])]
        for component in components.dropFirst(2) {
            if component == 0 {
                bytes.append(0)
                continue
            }
            var v = component
            var encoded: [UInt8] = []
            while v > 0 {
                encoded.insert(UInt8(v & 0x7F), at: 0)
                v >>= 7
            }
            for i in 0..<(encoded.count - 1) {
                encoded[i] |= 0x80
            }
            bytes.append(contentsOf: encoded)
        }
        return tag(0x06, Data(bytes))
    }

    static func utcTime(_ date: Date) -> Data {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyMMddHHmmss'Z'"
        return tag(0x17, Data(formatter.string(from: date).utf8))
    }
}
#endif
