import Foundation
import Testing
@testable import AirPortCore

@Suite("ACP Protocol Tests")
struct ACPProtocolTests {
    @Test("Packet encode and decode round-trip preserves 128-byte header and payload")
    func packetEncodeDecodeRoundTrip() throws {
        let key = ACPCrypto.makeHeaderKey(password: SecretValue("example-pass"))
        let body = ACPWireElement.encodeGetPropRequest(names: [ACPPropertyKey.baseStationName, ACPPropertyKey.firmwareVersion])
        let packet = ACPPacket(flags: 4, command: .getProperty, headerKey: key, body: body)
        let encoded = packet.encode()
        #expect(encoded.count == ACPPacket.headerSize + body.count)

        let decoded = try ACPPacket.decode(encoded)
        #expect(decoded == packet)
        #expect(decoded.flags == 4)
        #expect(decoded.command == .getProperty)
        #expect(decoded.headerKey == key)
    }

    @Test("Packet rejects invalid magic and corrupt checksum")
    func packetRejectsInvalidMagicAndCorruptChecksum() {
        let packet = ACPPacket(command: .setProperty)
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

    @Test("Wire element stream decodes until zero terminator even on sliced Data")
    func wireElementStreamDecode() {
        var stream = Data(repeating: 0xAA, count: ACPPacket.headerSize)
        stream.append(ACPWireElement(name: ACPPropertyKey.baseStationName, data: Data("Living Room Base Station\0".utf8)).encode())
        stream.append(ACPWireElement(name: ACPPropertyKey.modelCode, data: Data([0, 0, 0, 115])).encode())
        stream.append(ACPWireElement(name: "\0\0\0\0", data: Data()).encode())
        stream.removeFirst(ACPPacket.headerSize) // Simulate non-zero startIndex Data slice

        let decoded = ACPWireElement.decodeStream(stream)
        #expect(decoded.count == 2)
        #expect(ACPPropertyValue.fromWireBytes(decoded[0].data, forKey: decoded[0].name) == .string("Living Room Base Station"))
        #expect(ACPPropertyValue.fromWireBytes(decoded[1].data, forKey: decoded[1].name) == .uint32(115))
    }

    @Test("Crypto key derivation and header keystream are deterministic")
    func cryptoKeyDerivationAndHeaderKey() {
        let baseKey = Data([0x10, 0x75, 0xE8, 0x06, 0xF4, 0x77, 0x0C, 0xD4])
        let derived = ACPCrypto.deriveModelKey(baseKey: baseKey)
        #expect(derived[0] == (0x10 ^ 0x19))
        #expect(derived[1] == (0x75 ^ 0x1A))

        let stream = ACPCrypto.headerKeystream(length: 32)
        #expect(stream.count == 32)
        let keyA = ACPCrypto.makeHeaderKey(password: SecretValue("public"))
        let keyB = ACPCrypto.makeHeaderKey(password: SecretValue("public"))
        #expect(keyA == keyB)
        #expect(keyA[0] == (stream[0] ^ UInt8(ascii: "p")))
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

    @Test("Firmware catalog parser extracts sorted entries for AirPort10,115")
    func firmwareCatalogParser() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
          <key>firmwareUpdates</key>
          <array>
            <dict>
              <key>productID</key><string>115</string>
              <key>version</key><string>7.6.9</string>
              <key>sizeInBytes</key><integer>5679928</integer>
              <key>location</key><string>http://apsu.apple.com/data/115/7.6.9.basebinary</string>
            </dict>
            <dict>
              <key>productID</key><string>115</string>
              <key>version</key><string>7.8.1</string>
              <key>sizeInBytes</key><integer>6098300</integer>
              <key>location</key><string>http://apsu.apple.com/data/115/7.8.1.basebinary</string>
              <key>newest</key><true/>
            </dict>
            <dict>
              <key>productID</key><string>120</string>
              <key>version</key><string>7.9.1</string>
              <key>sizeInBytes</key><integer>9999999</integer>
            </dict>
          </array>
        </dict>
        </plist>
        """.data(using: .utf8)!

        let packages = try DefaultFirmwareService.parseCatalogPlist(xml, for: "AirPort10,115")
        #expect(packages.count == 2)
        #expect(packages[0].version == "7.8.1")
        #expect(packages[0].isNewest == true)
        #expect(packages[0].sizeBytes == 6_098_300)
        #expect(packages[1].version == "7.6.9")
    }
}
