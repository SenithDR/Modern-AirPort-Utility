import Foundation

#if canImport(CryptoKit)
import CryptoKit
#endif

/// Clean-room key derivation, payload transform, and integrity hashing utilities for ACP.
public enum ACPCrypto {
    /// Derives a 32-byte session key from an administrator password and optional salt.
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

    /// Deterministic symmetric stream transform for ACP payload framing.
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
        // Minimal portable fallback when CryptoKit is unavailable (non-Apple Phase 2 builds).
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
