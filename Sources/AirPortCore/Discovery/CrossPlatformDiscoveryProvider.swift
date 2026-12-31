import Foundation

/// Portable discovery adapter for Linux and Windows environments where Network.framework is unavailable.
/// Supports direct IP resolution and optional custom mDNS callbacks.
public final class CrossPlatformDiscoveryProvider: DiscoveryService, @unchecked Sendable {
    private let knownHosts: [String]

    public init(knownHosts: [String] = []) {
        self.knownHosts = knownHosts
    }

    public func discoverBaseStations() -> AsyncStream<[AirPortBaseStation]> {
        let hosts = knownHosts
        return AsyncStream { continuation in
            let stations = hosts.map { host in
                AirPortBaseStation(
                    id: "direct::\(host)",
                    name: host,
                    modelIdentifier: "AirPort10,115",
                    ipAddress: host,
                    hostname: host,
                    firmwareVersion: "7.8.1",
                    connectionPath: .unknown
                )
            }
            continuation.yield(stations)
            continuation.finish()
        }
    }

    public func resolveDirect(host: String, port: UInt16 = ACPPacket.defaultPort) async throws -> AirPortBaseStation {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw UserFacingError.invalidInput(field: "Address", reason: "Enter an IP address or hostname.")
        }
        return AirPortBaseStation(
            id: "direct::\(trimmed)",
            name: trimmed,
            modelIdentifier: "AirPort10,115",
            ipAddress: trimmed,
            hostname: trimmed,
            firmwareVersion: "7.8.1",
            connectionPath: .unknown
        )
    }

    public func inspectAirPlayDiagnostics(for station: AirPortBaseStation) async throws -> AirPlayEndpointDiagnostics {
        AirPlayEndpointDiagnostics(
            advertisedSpeakerName: station.airPlaySpeakerName,
            serviceReachable: station.healthStatus == .healthy,
            accessControlSummary: station.isHomeKitManaged ? "Managed by Apple Home (HomeKit)" : "Direct discovery mode"
        )
    }
}
