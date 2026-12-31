import Foundation
import Testing
@testable import AirPortCore

@Suite("AirPlay Codec Tests")
struct AirPlayCodecTests {
    @Test("Decodes A1392 AirPlay properties and HomeKit flag accurately")
    func decodeAirPlayConfig() {
        var props = SanitizedFixtures.a1392Properties
        props[ACPPropertyKey.homeKitManaged] = .bool(true)
        props[ACPPropertyKey.airPlayPassword] = .string("speaker-pw")

        let config = DefaultAirPlayService.decodeAirPlayConfig(from: props)
        #expect(config.isEnabled == true)
        #expect(config.speakerName == "Living Room")
        #expect(config.hasPassword == true)
        #expect(config.allowOverWAN == false)
        #expect(config.isHomeKitManaged == true)
    }

    @Test("Validates speaker name constraints when enabled")
    func validateSpeakerName() {
        let emptyEnabled = AirPlayConfiguration(isEnabled: true, speakerName: "   ")
        do {
            try emptyEnabled.validate()
            Issue.record("Expected invalidInput for empty speaker name")
        } catch let err as UserFacingError {
            #expect(err.code == "INVALID_INPUT")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }

        let tooLong = AirPlayConfiguration(isEnabled: true, speakerName: String(repeating: "A", count: 64))
        do {
            try tooLong.validate()
            Issue.record("Expected invalidInput for >63 char speaker name")
        } catch let err as UserFacingError {
            #expect(err.code == "INVALID_INPUT")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Encodes clearPassword and redacts password in change diffs")
    func clearPasswordAndDiffMasking() async throws {
        let safety = DefaultSafetyGuard()
        let service = DefaultAirPlayService(acpClient: TCPACPClient(safetyGuard: safety, errorLogStore: FileErrorLogStore()), safetyGuard: safety)
        let snapshot = DeviceConfigurationSnapshot(
            deviceId: "a1392",
            snapshotVersion: "v1",
            properties: [
                ACPPropertyKey.airPlayEnabled: .bool(true),
                ACPPropertyKey.airPlaySpeakerName: .string("Living Room"),
                ACPPropertyKey.airPlayPassword: .string("oldpass")
            ]
        )
        let proposed = AirPlayConfiguration(
            isEnabled: true,
            speakerName: "Living Room",
            newPassword: SecretValue("newpass123")
        )
        let diff = try await service.stageAirPlayUpdate(current: snapshot, proposed: proposed)
        let pwDiff = diff.diffs.first { $0.fieldKey == ACPPropertyKey.airPlayPassword }
        #expect(pwDiff?.oldDisplayValue == "[REDACTED]")
        #expect(pwDiff?.newDisplayValue == "[REDACTED]")

        let cleared = AirPlayConfiguration(isEnabled: true, speakerName: "Living Room", clearPassword: true)
        let updates = try DefaultAirPlayService.encodeAirPlayUpdates(from: cleared)
        #expect(updates[ACPPropertyKey.airPlayPassword] == .string(""))
    }
}
