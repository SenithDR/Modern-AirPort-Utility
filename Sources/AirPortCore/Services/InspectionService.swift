import Foundation

public protocol InspectionService: Sendable {
    func fetchSummary(session: ACPSession) async throws -> AirPortBaseStation
    func fetchConnectedClients(session: ACPSession) async throws -> [ConnectedClient]
    func fetchWarnings(session: ACPSession) async throws -> [DeviceWarning]
}

/// Strictly read-only inspection service layered over ACPClient.
public final class DefaultInspectionService: InspectionService, @unchecked Sendable {
    private let acpClient: ACPClient

    public init(acpClient: ACPClient) {
        self.acpClient = acpClient
    }

    public func fetchSummary(session: ACPSession) async throws -> AirPortBaseStation {
        let props = try await acpClient.readProperties(session: session)
        let name: String
        if case let .string(s) = props[ACPPropertyKey.baseStationName] {
            name = s
        } else {
            name = session.host
        }
        let firmware: String
        if case let .string(s) = props[ACPPropertyKey.firmwareVersion] {
            firmware = s
        } else {
            firmware = session.firmwareVersion
        }
        let speakerName: String?
        if case let .string(s) = props[ACPPropertyKey.airPlaySpeakerName] {
            speakerName = s
        } else {
            speakerName = nil
        }
        let homeKit: Bool
        if case let .bool(b) = props[ACPPropertyKey.homeKitManaged] {
            homeKit = b
        } else {
            homeKit = false
        }
        let path: ConnectionPath
        if case let .uint32(mode) = props[ACPPropertyKey.wirelessMode] {
            switch mode {
            case 0: path = .ethernet
            case 2: path = .wifiClient
            case 3: path = .wifiExtend
            default: path = .unknown
            }
        } else {
            path = .unknown
        }

        let warnings = extractWarnings(from: props)
        return AirPortBaseStation(
            id: session.deviceId,
            name: name,
            modelIdentifier: session.modelIdentifier,
            ipAddress: session.host,
            hostname: session.host,
            firmwareVersion: firmware,
            airPlaySpeakerName: speakerName,
            connectionPath: path,
            warnings: warnings,
            isHomeKitManaged: homeKit
        )
    }

    public func fetchConnectedClients(session: ACPSession) async throws -> [ConnectedClient] {
        // Read-only client extraction placeholder mapped cleanly when ACP returns client tables.
        _ = try await acpClient.readProperties(session: session)
        return []
    }

    public func fetchWarnings(session: ACPSession) async throws -> [DeviceWarning] {
        let props = try await acpClient.readProperties(session: session)
        return extractWarnings(from: props)
    }

    private func extractWarnings(from props: [String: ACPPropertyValue]) -> [DeviceWarning] {
        var warnings: [DeviceWarning] = []
        if case let .bool(homeKit) = props[ACPPropertyKey.homeKitManaged], homeKit {
            warnings.append(DeviceWarning(
                code: "HOMEKIT_MANAGED",
                severity: .info,
                title: "Managed by Apple Home",
                explanation: "This AirPort Express is paired as a HomeKit accessory. Some AirPlay access settings are managed in the Apple Home app."
            ))
        }
        return warnings
    }
}
