import Foundation
import Testing
@testable import AirPortCore

@Suite("Configuration Validation Tests")
struct ConfigurationValidationTests {
    @Test("Rejects invalid static IPv4 and short WPA2 passphrase")
    func invalidIPAndWPA2Passphrase() {
        let badInternet = InternetConfiguration(connectionMethod: .staticIP, ipv4Address: "999.10.30.1")
        do {
            try badInternet.validate()
            Issue.record("Expected invalidInput for IPv4")
        } catch let err as UserFacingError {
            #expect(err.code == "INVALID_INPUT")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }

        let badWiFi = WirelessConfiguration(
            networkMode: .create,
            ssid: "HomeWiFi",
            securityMode: .wpa2Personal,
            passphrase: SecretValue("short")
        )
        do {
            try badWiFi.validate()
            Issue.record("Expected invalidInput for short WPA2 passphrase")
        } catch let err as UserFacingError {
            #expect(err.code == "INVALID_INPUT")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Validates Wi-Fi Off with Bridge Mode and emits self-lockout warning when connected wirelessly")
    func wifiOffAndBridgeModeSelfLockout() async throws {
        let safety = DefaultSafetyGuard()
        let service = DefaultConfigurationService(
            acpClient: TCPACPClient(safetyGuard: safety, errorLogStore: FileErrorLogStore()),
            safetyGuard: safety
        )

        let current = DeviceConfigurationSnapshot(
            deviceId: "a1392",
            snapshotVersion: "v1",
            properties: [
                ACPPropertyKey.baseStationName: .string("Living Room Base Station"),
                ACPPropertyKey.wirelessMode: .uint32(WirelessNetworkMode.joinClient.rawValue),
                ACPPropertyKey.routerMode: .uint32(RouterMode.dhcpAndNAT.rawValue)
            ],
            connectionPathIsWireless: true
        )

        let proposed = CoreConfigurationSnapshot(
            baseStation: BaseStationConfiguration(name: "Living Room Base Station"),
            internet: InternetConfiguration(connectionMethod: .dhcp),
            wireless: WirelessConfiguration(networkMode: .off),
            network: NetworkConfiguration(routerMode: .bridgeMode)
        )
        try proposed.validate()
        let diff = try await service.stageCoreUpdate(current: current, proposed: proposed)
        #expect(diff.warnings.contains { $0.code == "LOCKOUT_WIFI_OFF" })
        #expect(diff.warnings.contains { $0.code == "NETWORK_ROUTER_MODE_CHANGE" })
    }
}
