import Foundation
import Testing
@testable import AirPortCore

@Suite("BackupService Tests")
struct BackupServiceTests {
    @Test("Round-trips .baseconfig omitting Advanced Options")
    func baseConfigRoundTrip() throws {
        let service = DefaultBackupService()
        let snapshot = DeviceConfigurationSnapshot(
            deviceId: "a1392",
            snapshotVersion: "v1",
            properties: SanitizedFixtures.a1392Properties
        )
        let exported = try service.exportBackup(
            snapshot: snapshot,
            modelIdentifier: "AirPort10,115",
            firmwareVersion: "7.8.1",
            format: .baseconfig,
            sections: Set(BackupSection.allCases)
        )
        #expect(exported.includesAdvancedOptions == false)
        let imported = try service.importBackup(data: exported.payload, format: .baseconfig, deviceId: "a1392")
        #expect(imported.properties[ACPPropertyKey.airPlaySpeakerName] == .string("Living Room"))
        #expect(imported.properties[ACPPropertyKey.snmpEnabled] == nil)
    }

    @Test("Round-trips .apxconfig preserving Advanced Options and supports selective import")
    func apxConfigRoundTripAndSelectiveImport() throws {
        let service = DefaultBackupService()
        let snapshot = DeviceConfigurationSnapshot(
            deviceId: "a1392",
            snapshotVersion: "v1",
            properties: SanitizedFixtures.a1392Properties
        )
        let exported = try service.exportBackup(
            snapshot: snapshot,
            modelIdentifier: "AirPort10,115",
            firmwareVersion: "7.8.1",
            format: .apxconfig,
            sections: Set(BackupSection.allCases)
        )
        #expect(exported.includesAdvancedOptions == true)

        let fullImport = try service.importBackup(data: exported.payload, format: .apxconfig, deviceId: "a1392")
        #expect(fullImport.properties[ACPPropertyKey.transmitPower] == .uint32(100))
        #expect(fullImport.properties[ACPPropertyKey.statusLEDMode] == .uint32(1))

        let airPlayOnly = try service.importBackup(
            data: exported.payload,
            format: .apxconfig,
            deviceId: "a1392",
            selectedSections: [.airPlay]
        )
        #expect(airPlayOnly.properties[ACPPropertyKey.airPlaySpeakerName] == .string("Living Room"))
        #expect(airPlayOnly.properties[ACPPropertyKey.transmitPower] == nil)
    }
}
