import Foundation
import Testing
@testable import AirPortCore

@Suite("ACP Protocol Tests")
struct ACPProtocolTests {
    @Test("Packet encode and decode round-trip preserves payload")
    func packetEncodeDecodeRoundTrip() throws {
        let payload = try ACPPropertyCodec.encode(SanitizedFixtures.a1392Properties)
        let packet = ACPPacket(command: .getProperty, elementCount: UInt32(SanitizedFixtures.a1392Properties.count), body: payload)
        let encoded = packet.encode()
        #expect(encoded.count == ACPPacket.headerSize + payload.count)

        let decoded = try ACPPacket.decode(encoded)
        #expect(decoded == packet)
        let props = try ACPPropertyCodec.decode(decoded.body)
        #expect(props == SanitizedFixtures.a1392Properties)
    }

    @Test("Packet rejects invalid magic and corrupt checksum")
    func packetRejectsInvalidMagicAndCorruptChecksum() {
        let packet = ACPPacket(command: .restart)
        var bytes = packet.encode()
        bytes[0] = UInt8(ascii: "X")
        #expect(throws: ACPProtocolError.invalidMagic) {
            try ACPPacket.decode(bytes)
        }

        var corrupt = packet.encode()
        corrupt[20] ^= 0xFF
        #expect(throws: ACPProtocolError.invalidHeaderChecksum) {
            try ACPPacket.decode(corrupt)
        }
    }

    @Test("Crypto key derivation and symmetric transform round-trip")
    func cryptoKeyDerivationAndTransformRoundTrip() {
        let baseKey = Data([0x10, 0x75, 0xE8, 0x06, 0xF4, 0x77, 0x0C, 0xD4])
        let derived = ACPCrypto.deriveModelKey(baseKey: baseKey)
        #expect(derived[0] == (0x10 ^ 0x19))
        #expect(derived[1] == (0x75 ^ 0x1A))

        let sessionKey = ACPCrypto.deriveSessionKey(password: SecretValue("example-pass"))
        let plain = Data("Sky Lounge APE".utf8)
        let cipher = ACPCrypto.transformPayload(plain, key: sessionKey)
        #expect(cipher != plain)
        let decrypted = ACPCrypto.transformPayload(cipher, key: sessionKey)
        #expect(decrypted == plain)
    }

    @Test("Legacy pre-7.x 802.11g model is rejected with unsupported error")
    func hardwareSupportEvaluatorRejectsLegacyPre7x() {
        #expect(HardwareSupportEvaluator.isSupported(modelIdentifier: "AirPort10,115", firmwareVersion: "7.8.1"))
        #expect(!HardwareSupportEvaluator.isSupported(modelIdentifier: "AirPort4,102", firmwareVersion: "6.3"))

        do {
            try HardwareSupportEvaluator.validateSupport(modelIdentifier: "AirPort4,102", firmwareVersion: "6.3")
            Issue.record("Expected unsupportedLegacyModel error")
        } catch let userError as UserFacingError {
            #expect(userError.code == "UNSUPPORTED_LEGACY_MODEL")
        } catch {
            Issue.record("Unexpected error type: \(error)")
        }
    }
}
