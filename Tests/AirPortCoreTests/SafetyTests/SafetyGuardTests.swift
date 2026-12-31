import Foundation
import Testing
@testable import AirPortCore

@Suite("SafetyGuard Tests")
struct SafetyGuardTests {
    @Test("Preview diffs mask secrets and detect self-lockout risks")
    func previewDiffsMasksSecretsAndDetectsSelfLockout() async {
        let safety = DefaultSafetyGuard()
        let current = DeviceConfigurationSnapshot(
            deviceId: "a1392-1",
            snapshotVersion: "v1",
            properties: [
                ACPPropertyKey.airPlaySpeakerName: .string("Living Room"),
                ACPPropertyKey.baseStationPassword: .string("old-secret"),
                ACPPropertyKey.wirelessMode: .uint32(2),
                ACPPropertyKey.routerMode: .uint32(2)
            ],
            connectionPathIsWireless: true
        )
        let proposed: [String: ACPPropertyValue] = [
            ACPPropertyKey.airPlaySpeakerName: .string("Studio Speakers"),
            ACPPropertyKey.baseStationPassword: .string("new-secret"),
            ACPPropertyKey.wirelessMode: .uint32(0),
            ACPPropertyKey.routerMode: .uint32(0)
        ]

        let changeSet = await safety.previewChanges(current: current, proposedProperties: proposed, action: .applyConfiguration)
        #expect(changeSet.diffs.count == 4)

        let pwDiff = changeSet.diffs.first { $0.fieldKey == ACPPropertyKey.baseStationPassword }
        #expect(pwDiff?.oldDisplayValue == "[REDACTED]")
        #expect(pwDiff?.newDisplayValue == "[REDACTED]")
        #expect(changeSet.warnings.contains { $0.code == "LOCKOUT_WIFI_OFF" })
        #expect(changeSet.warnings.contains { $0.code == "NETWORK_ROUTER_MODE_CHANGE" })
    }

    @Test("Confirmation tokens are single-use and expire")
    func singleUseConfirmationTokenAndExpiry() async throws {
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        final class Clock: @unchecked Sendable { var now: Date; init(_ d: Date) { now = d } }
        let clock = Clock(base)
        let safety = DefaultSafetyGuard(tokenLifetimeSeconds: 60, nowProvider: { clock.now })

        let token = await safety.mintToken(forDevice: "dev-1", action: .applyConfiguration)
        try await safety.validateAndConsume(token: token, forDevice: "dev-1", action: .applyConfiguration)

        do {
            try await safety.validateAndConsume(token: token, forDevice: "dev-1", action: .applyConfiguration)
            Issue.record("Expected invalidConfirmationToken on token replay")
        } catch let err as UserFacingError {
            #expect(err.code == "CONFIRMATION_REQUIRED")
        }

        let expiredToken = await safety.mintToken(forDevice: "dev-1", action: .restart)
        clock.now = base.addingTimeInterval(61)
        do {
            try await safety.validateAndConsume(token: expiredToken, forDevice: "dev-1", action: .restart)
            Issue.record("Expected invalidConfirmationToken after expiry")
        } catch let err as UserFacingError {
            #expect(err.code == "CONFIRMATION_REQUIRED")
        }
    }

    @Test("Concurrent edit snapshot version mismatch is rejected")
    func concurrentEditSnapshotVersionConflictRejection() {
        let safety = DefaultSafetyGuard()
        do {
            try safety.assertNoConcurrentModification(expectedSnapshotVersion: "v1", currentSnapshotVersion: "v2")
            Issue.record("Expected concurrentEditConflict")
        } catch let err as UserFacingError {
            #expect(err.code == "CONCURRENT_EDIT_CONFLICT")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("stageCoreUpdate emits only changed fields with readable labels and values")
    func stageCoreUpdateOnlyEmitsRealDiffs() async throws {
        let safety = DefaultSafetyGuard()
        let service = DefaultConfigurationService(
            acpClient: TCPACPClient(safetyGuard: safety, errorLogStore: FileErrorLogStore()),
            safetyGuard: safety
        )
        let current = DeviceConfigurationSnapshot(
            deviceId: "a1392-1",
            snapshotVersion: "v1",
            properties: [
                ACPPropertyKey.baseStationName: .string("Example Base Station"),
                ACPPropertyKey.routerMode: .uint32(RouterMode.bridgeMode.rawValue)
            ]
        )
        var proposed = DefaultConfigurationService.decodeCoreConfig(from: current.properties)
        proposed.network.routerMode = .dhcpAndNAT

        let changeSet = try await service.stageCoreUpdate(current: current, proposed: proposed)
        #expect(changeSet.diffs.count == 1)
        #expect(changeSet.diffs[0].fieldKey == ACPPropertyKey.routerMode)
        #expect(changeSet.diffs[0].fieldLabel == "Router Mode")
        #expect(changeSet.diffs[0].oldDisplayValue == "Off (Bridge Mode)")
        #expect(changeSet.diffs[0].newDisplayValue == "DHCP and NAT")
        #expect(changeSet.diffs[0].section == "Network")
    }
}
