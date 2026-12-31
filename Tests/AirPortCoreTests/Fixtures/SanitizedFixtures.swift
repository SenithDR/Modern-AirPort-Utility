import Foundation
@testable import AirPortCore

/// Credential-free sanitized fixtures for deterministic unit testing.
enum SanitizedFixtures {
    static let a1392Properties: [String: ACPPropertyValue] = [
        ACPPropertyKey.baseStationName: .string("Living Room Base Station"),
        ACPPropertyKey.firmwareVersion: .string("7.8.1"),
        ACPPropertyKey.modelCode: .uint32(115),
        ACPPropertyKey.airPlayEnabled: .bool(true),
        ACPPropertyKey.airPlaySpeakerName: .string("Living Room"),
        ACPPropertyKey.airPlayOverWAN: .bool(false),
        ACPPropertyKey.homeKitManaged: .bool(false),
        ACPPropertyKey.wirelessMode: .uint32(0), // off (wired Ethernet)
        ACPPropertyKey.routerMode: .uint32(0),   // bridge mode
        ACPPropertyKey.snmpEnabled: .bool(false),
        ACPPropertyKey.statusLEDMode: .uint32(1),
        ACPPropertyKey.transmitPower: .uint32(100)
    ]

    static let legacyPre7xProperties: [String: ACPPropertyValue] = [
        ACPPropertyKey.baseStationName: .string("Old Express"),
        ACPPropertyKey.firmwareVersion: .string("6.3"),
        ACPPropertyKey.modelCode: .uint32(102)
    ]

    static let sampleBaseConfigXML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
        <key>syNm</key>
        <string>Living Room Base Station</string>
        <key>syVs</key>
        <string>7.8.1</string>
        <key>syAP</key>
        <integer>115</integer>
        <key>auNN</key>
        <string>Living Room</string>
        <key>auRR</key>
        <true/>
    </dict>
    </plist>
    """.data(using: .utf8)!
}
