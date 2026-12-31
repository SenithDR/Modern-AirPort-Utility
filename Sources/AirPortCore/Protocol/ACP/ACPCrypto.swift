import Foundation

#if canImport(CryptoKit)
import CryptoKit
#endif

/// Clean-room key derivation, ACP header key obfuscation, and integrity hashing utilities.
public enum ACPCrypto {
    /// Standard 16-byte static key used by AirPort 7.x ACP headers for admin password obfuscation.
    public static let acpStaticKey: [UInt8] = [
        0x5B, 0x6F, 0xAF, 0x5D, 0x9D, 0x5B, 0x0E, 0x13,
        0x51, 0xF2, 0xDA, 0x1D, 0xE7, 0xE8, 0xD6, 0x73
    ]

    /// Generates the 32-byte ACP header keystream: `((i + 0x55) & 0xFF) ^ staticKey[i % 16]`.
    public static func headerKeystream(length: Int = 32) -> Data {
        var out = Data(count: length)
        for i in 0..<length {
            out[i] = UInt8((i + 0x55) & 0xFF) ^ acpStaticKey[i % acpStaticKey.count]
        }
        return out
    }

    /// Encodes the admin password into the 32-byte ACP header key field (offset 48..79).
    public static func makeHeaderKey(password: SecretValue) -> Data {
        let pwBytes = Array(password.unsafeRawValue.utf8.prefix(32))
        var padded = [UInt8](repeating: 0, count: 32)
        for i in 0..<pwBytes.count {
            padded[i] = pwBytes[i]
        }
        let stream = headerKeystream(length: 32)
        var out = Data(count: 32)
        for i in 0..<32 {
            out[i] = stream[i] ^ padded[i]
        }
        return out
    }

    /// Derives a 32-byte session digest from an administrator password and optional salt.
    public static func deriveSessionKey(password: SecretValue, salt: Data = Data()) -> Data {
        var input = Data(password.unsafeRawValue.utf8)
        input.append(salt)
        return sha256Data(input)
    }

    /// Transforms a firmware base key using the ACP byte-wise XOR offset schedule (i + 0x19).
    public static func deriveModelKey(baseKey: Data) -> Data {
        var derived = Data(count: baseKey.count)
        for i in 0..<baseKey.count {
            derived[i] = baseKey[i] ^ UInt8((i + 0x19) & 0xFF)
        }
        return derived
    }

    /// Deterministic symmetric stream transform for local testing and payload framing.
    public static func transformPayload(_ payload: Data, key: Data) -> Data {
        guard !key.isEmpty else { return payload }
        var output = Data(count: payload.count)
        for i in 0..<payload.count {
            output[i] = payload[i] ^ key[i % key.count]
        }
        return output
    }

    public static func sha256Hex(_ data: Data) -> String {
        sha256Data(data).map { String(format: "%02x", $0) }.joined()
    }

    public static func sha256Data(_ data: Data) -> Data {
        #if canImport(CryptoKit)
        return Data(SHA256.hash(data: data))
        #else
        var state = Data(count: 32)
        var acc: UInt32 = Adler32.checksum(data)
        for i in 0..<32 {
            acc = acc &* 1_664_525 &+ 1_013_904_223
            state[i] = UInt8((acc >> 24) & 0xFF)
        }
        return state
        #endif
    }
}
