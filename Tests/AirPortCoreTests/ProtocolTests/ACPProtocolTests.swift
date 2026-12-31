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

    @Test("Decodes and encodes 7.8.1 2-byte auRR, non-NUL strings, and 4-byte IPv4 addresses")
    func airPort781WireEncoding() {
        #expect(ACPPropertyValue.fromWireBytes(Data([0x00, 0x01]), forKey: ACPPropertyKey.airPlayEnabled) == .bool(true))
        #expect(ACPPropertyValue.fromWireBytes(Data([0x00, 0x00]), forKey: ACPPropertyKey.airPlayEnabled) == .bool(false))
        #expect(ACPPropertyValue.bool(true).toWireBytes(forKey: ACPPropertyKey.airPlayEnabled) == Data([0x00, 0x01]))
        #expect(ACPPropertyValue.bool(false).toWireBytes(forKey: ACPPropertyKey.airPlayEnabled) == Data([0x00, 0x00]))

        #expect(ACPPropertyValue.string("Living Room").toWireBytes(forKey: ACPPropertyKey.airPlaySpeakerName) == Data("Living Room".utf8))

        let ipData = Data([10, 0, 1, 1])
        #expect(ACPPropertyValue.fromWireBytes(ipData, forKey: ACPPropertyKey.wanIPv4Address) == .string("10.0.1.1"))
        #expect(ACPPropertyValue.string("10.0.1.1").toWireBytes(forKey: ACPPropertyKey.wanIPv4Address) == ipData)
    }

    @Test("CFB0Decoder and normalize7xProperties decode sanitized Prof payload")
    func cfb0ProfileNormalization() throws {
        var cfb = Data("CFB0".utf8)
        func appendString(_ s: String) {
            cfb.append(0x70)
            cfb.append(Data(s.utf8))
            cfb.append(0x00)
        }
        cfb.append(0xD0) // root dict
        appendString("restoreProfile")
        cfb.append(0xD0) // restoreProfile dict
        appendString("auRR"); cfb.append(contentsOf: [0x10, 0x01])
        appendString("auNN"); appendString("Living Room")
        appendString("raTr"); cfb.append(contentsOf: [0x12, 0xFF, 0xFF, 0xFF, 0xFF])
        appendString("WiFi")
        cfb.append(0xD0)
        appendString("radios")
        cfb.append(0xA0)
        cfb.append(0xD0)
        appendString("raSt"); cfb.append(contentsOf: [0x10, 0x03])
        appendString("raNm"); appendString("ExampleWiFi")
        appendString("raPo"); cfb.append(contentsOf: [0x10, 100])
        cfb.append(0x00) // end radio[0]
        cfb.append(0x00) // end radios
        cfb.append(0x00) // end WiFi
        cfb.append(0x00) // end restoreProfile
        cfb.append(0x00) // end root
        cfb.append(Data("END!".utf8))

        let decoded = try CFB0Decoder.decode(cfb)
        #expect(decoded.dictionaryValue?["restoreProfile"]?.dictionaryValue?["auNN"]?.stringValue == "Living Room")

        let normalized = TCPACPClient.normalize7xProperties([
            ACPPropertyKey.profileBlob: .data(cfb),
            ACPPropertyKey.wanConfigValue: .uint32(0x8300),
            ACPPropertyKey.wanIPv4Address: .string("10.0.1.5"),
            ACPPropertyKey.dhcpLeaseSeconds: .uint32(86_400),
            ACPPropertyKey.snmpAccessFlags: .uint32(0x01)
        ])

        let airPlay = DefaultAirPlayService.decodeAirPlayConfig(from: normalized)
        #expect(airPlay.isEnabled == true)
        #expect(airPlay.speakerName == "Living Room")

        let core = DefaultConfigurationService.decodeCoreConfig(from: normalized)
        #expect(core.internet.connectionMethod == .dhcp)
        #expect(core.internet.ipv4Address == "10.0.1.5")
        #expect(core.network.routerMode == .bridgeMode)
        #expect(core.network.dhcpLeaseMinutes == 1440)
        #expect(core.wireless.networkMode == .off)
        #expect(core.wireless.ssid == "ExampleWiFi")

        let adv = DefaultAdvancedConfigurationService.decodeAdvancedConfig(from: normalized)
        #expect(adv.snmp.isEnabled == true)
        #expect(adv.snmp.allowOverWAN == false)
    }

    @Test("KnownDeviceStore tracks non-sensitive remembered hosts by canonical device ID")
    func knownDeviceStorePersistence() throws {
        let suiteName = "com.tarmac.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = KnownDeviceStore(defaults: defaults)
        store.recordRememberedHost("10.0.1.50", forDeviceID: "00:11:22:33:44:55")

        #expect(store.isRemembered(deviceID: "00:11:22:33:44:55") == true)
        #expect(store.host(forDeviceID: "00:11:22:33:44:55") == "10.0.1.50")
        #expect(store.rememberedDeviceIDs() == ["00:11:22:33:44:55"])

        store.removeRememberedHost(forDeviceID: "00:11:22:33:44:55")
        #expect(store.isRemembered(deviceID: "00:11:22:33:44:55") == false)
        #expect(store.host(forDeviceID: "00:11:22:33:44:55") == nil)
    }

    @Test("Prof raNA/raDS determines Bridge Mode even when raTr is 0, and extracts timz.zoneName")
    func bridgeModeAndTimeZoneFromProf() throws {
        func buildProf(raNA: Bool, raDS: Bool, zoneName: String) -> Data {
            var cfb = Data("CFB0".utf8)
            func appendString(_ s: String) {
                cfb.append(0x70)
                cfb.append(Data(s.utf8))
                cfb.append(0x00)
            }
            cfb.append(0xD0)
            appendString("restoreProfile")
            cfb.append(0xD0)
            appendString("raTr"); cfb.append(contentsOf: [0x10, 0x00])
            appendString("raNA"); cfb.append(raNA ? 0x09 : 0x08)
            appendString("raDS"); cfb.append(raDS ? 0x09 : 0x08)
            appendString("timz")
            cfb.append(0xD0)
            appendString("zoneName"); appendString(zoneName)
            cfb.append(0x00)
            cfb.append(0x00)
            cfb.append(0x00)
            cfb.append(Data("END!".utf8))
            return cfb
        }

        let bridgeNorm = TCPACPClient.normalize7xProperties([
            ACPPropertyKey.profileBlob: .data(buildProf(raNA: false, raDS: false, zoneName: "UTC"))
        ])
        let bridgeCore = DefaultConfigurationService.decodeCoreConfig(from: bridgeNorm)
        #expect(bridgeCore.network.routerMode == .bridgeMode)
        #expect(bridgeCore.baseStation.timeZoneIdentifier == "UTC")

        let dhcpOnlyNorm = TCPACPClient.normalize7xProperties([
            ACPPropertyKey.profileBlob: .data(buildProf(raNA: false, raDS: true, zoneName: "America/New_York"))
        ])
        let dhcpOnlyCore = DefaultConfigurationService.decodeCoreConfig(from: dhcpOnlyNorm)
        #expect(dhcpOnlyCore.network.routerMode == .dhcpOnly)
        #expect(dhcpOnlyCore.baseStation.timeZoneIdentifier == "America/New_York")

        let natNorm = TCPACPClient.normalize7xProperties([
            ACPPropertyKey.profileBlob: .data(buildProf(raNA: true, raDS: true, zoneName: "Europe/London"))
        ])
        #expect(DefaultConfigurationService.decodeCoreConfig(from: natNorm).network.routerMode == .dhcpAndNAT)
    }

    @Test("ACPPropertyCatalog provides plain-English labels, descriptions, and formatted values")
    func propertyCatalogFormatting() {
        for key in ["auRR", "ntMd", "inV6", "inDM", "LEDc", "Prof", "dhLe", "dhLs"] {
            let meta = ACPPropertyCatalog.metadata(for: key)
            #expect(!meta.label.isEmpty)
            #expect(!meta.description.isEmpty)
            #expect(meta.label != key)
        }
        #expect(ACPPropertyCatalog.formatValue(.uint32(0), forKey: ACPPropertyKey.routerMode) == "Off (Bridge Mode)")
        #expect(ACPPropertyCatalog.formatValue(.uint32(2), forKey: ACPPropertyKey.routerMode) == "DHCP and NAT")
        #expect(ACPPropertyCatalog.formatValue(.uint32(1440), forKey: ACPPropertyKey.dhcpLeaseMinutes) == "1440 minutes")
        #expect(ACPPropertyCatalog.formatValue(.string("example"), forKey: ACPPropertyKey.airPlayPassword) == "[REDACTED]")
        #expect(ACPPropertyCatalog.formatValue(.string(""), forKey: ACPPropertyKey.domainName) == "None")
    }
}
