import Foundation
import Observation
import AirPortCore

public enum DetailTab: String, CaseIterable, Identifiable {
    case summary = "Summary"
    case airPlay = "AirPlay"
    case baseStation = "Base Station"
    case internet = "Internet"
    case wireless = "Wireless"
    case network = "Network"
    case auxiliary = "Hardware"
    case advanced = "Advanced"
    case firmware = "Firmware"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .summary: return "info.circle"
        case .airPlay: return "airplayaudio"
        case .baseStation: return "antenna.radiowaves.left.and.right"
        case .internet: return "globe"
        case .wireless: return "wifi"
        case .network: return "network"
        case .auxiliary: return "printer"
        case .advanced: return "slider.horizontal.3"
        case .firmware: return "cpu"
        }
    }
}

@MainActor
@Observable
public final class AppViewModel {
    public var devices: [AirPortBaseStation] = []
    public var selectedDeviceID: String?
    public var selectedTab: DetailTab = .summary
    public var activeSession: ACPSession?
    public var activeSnapshot: DeviceConfigurationSnapshot?
    public var connectedClients: [ConnectedClient] = []
    public var airPlayConfig: AirPlayConfiguration = AirPlayConfiguration(isEnabled: false, speakerName: "")
    public var airPlayDiagnostics: AirPlayEndpointDiagnostics?
    public var pendingChangeSet: PendingChangeSet?
    public var pendingAirPlayDraft: AirPlayConfiguration?
    public var activeError: UserFacingError?
    public var statusMessage: String?
    public var isLoading: Bool = false
    public var showingConfigureOther: Bool = false

    private let discoveryService: DiscoveryService
    private let safetyGuard: SafetyGuard
    private let acpClient: ACPClient
    private let inspectionService: InspectionService
    private let airPlayService: AirPlayService
    private let credentialStore: CredentialStore
    public let errorLogStore: FileErrorLogStore

    private var discoveryTask: Task<Void, Never>?

    public init() {
        let logStore = FileErrorLogStore()
        let safety = DefaultSafetyGuard()
        let client = TCPACPClient(safetyGuard: safety, errorLogStore: logStore)
        self.errorLogStore = logStore
        self.safetyGuard = safety
        self.acpClient = client
        self.discoveryService = NetworkDiscoveryProvider()
        self.inspectionService = DefaultInspectionService(acpClient: client)
        self.airPlayService = DefaultAirPlayService(acpClient: client, safetyGuard: safety)
        #if canImport(Security)
        self.credentialStore = KeychainCredentialStore()
        #else
        self.credentialStore = InMemoryCredentialStore()
        #endif
    }

    public var selectedDevice: AirPortBaseStation? {
        devices.first { $0.id == selectedDeviceID }
    }

    public func startDiscovery() {
        discoveryTask?.cancel()
        discoveryTask = Task { [weak self] in
            guard let self else { return }
            await self.errorLogStore.pruneIfNeeded()
            for await found in self.discoveryService.discoverBaseStations() {
                self.devices = found
                if self.selectedDeviceID == nil, let first = found.first {
                    self.selectedDeviceID = first.id
                }
            }
        }
    }

    public func refreshDiscovery() {
        activeError = nil
        statusMessage = "Scanning local network for AirPort base stations..."
        startDiscovery()
    }

    public func loadDiagnostics(for station: AirPortBaseStation) async {
        do {
            airPlayDiagnostics = try await discoveryService.inspectAirPlayDiagnostics(for: station)
        } catch {
            let friendly = (error as? UserFacingError) ?? .unexpected(operation: "reading AirPlay diagnostics")
            activeError = friendly
            await errorLogStore.recordError(
                operation: "airplay.diagnostics",
                deviceIdentifier: station.id,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func connectDirect(host: String, password: String, rememberInKeychain: Bool) async {
        activeError = nil
        isLoading = true
        defer { isLoading = false }

        do {
            let station = try await discoveryService.resolveDirect(host: host, port: ACPPacket.defaultPort)
            let secret = SecretValue(password)
            await errorLogStore.registerSecretForRedaction(secret)

            let session = try await acpClient.connect(
                host: station.ipAddress,
                port: ACPPacket.defaultPort,
                deviceId: station.id,
                modelIdentifier: station.modelIdentifier,
                firmwareVersion: station.firmwareVersion,
                password: secret
            )
            activeSession = session

            if rememberInKeychain {
                try credentialStore.save(password: secret, forDevice: station.id, kind: .baseStation)
            }

            let refreshed = try await inspectionService.fetchSummary(session: session)
            if let idx = devices.firstIndex(where: { $0.id == refreshed.id || $0.ipAddress == refreshed.ipAddress }) {
                devices[idx] = refreshed
            } else {
                devices.append(refreshed)
            }
            selectedDeviceID = refreshed.id

            let props = try await acpClient.readProperties(session: session)
            activeSnapshot = DeviceConfigurationSnapshot(
                deviceId: refreshed.id,
                snapshotVersion: UUID().uuidString,
                properties: props,
                connectionPathIsWireless: refreshed.connectionPath == .wifiClient || refreshed.connectionPath == .wifiExtend
            )
            airPlayConfig = DefaultAirPlayService.decodeAirPlayConfig(from: props)
            connectedClients = try await inspectionService.fetchConnectedClients(session: session)
            airPlayDiagnostics = try await discoveryService.inspectAirPlayDiagnostics(for: refreshed)
            showingConfigureOther = false
            statusMessage = "Connected to \(refreshed.name) (read-only)."
        } catch let err as UserFacingError {
            activeError = err
        } catch {
            let friendly = UserFacingError.deviceUnreachable(host: host)
            activeError = friendly
            await errorLogStore.recordError(
                operation: "direct.connect",
                deviceIdentifier: host,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func stageAirPlayUpdate(_ proposed: AirPlayConfiguration) async {
        activeError = nil
        guard let snapshot = activeSnapshot else {
            activeError = UserFacingError.invalidInput(field: "Session", reason: "Connect and authenticate with this base station before saving changes.")
            return
        }
        do {
            let changeSet = try await airPlayService.stageAirPlayUpdate(current: snapshot, proposed: proposed)
            if changeSet.diffs.isEmpty {
                statusMessage = "No AirPlay settings changed."
                return
            }
            pendingAirPlayDraft = proposed
            pendingChangeSet = changeSet
        } catch let err as UserFacingError {
            activeError = err
        } catch {
            let friendly = UserFacingError.unexpected(operation: "preparing AirPlay changes")
            activeError = friendly
            await errorLogStore.recordError(
                operation: "airplay.stage",
                deviceIdentifier: snapshot.deviceId,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func confirmPendingChanges() async {
        guard let changeSet = pendingChangeSet else { return }
        guard let session = activeSession else {
            pendingChangeSet = nil
            pendingAirPlayDraft = nil
            activeError = UserFacingError.invalidConfirmationToken()
            return
        }

        isLoading = true
        defer {
            isLoading = false
            pendingChangeSet = nil
            pendingAirPlayDraft = nil
        }

        do {
            if let draft = pendingAirPlayDraft {
                let updated = try await airPlayService.applyAirPlayUpdate(
                    session: session,
                    changeSet: changeSet,
                    proposed: draft,
                    confirmationToken: changeSet.confirmationToken
                )
                airPlayConfig = updated
                let props = try await acpClient.readProperties(session: session)
                activeSnapshot = DeviceConfigurationSnapshot(
                    deviceId: session.deviceId,
                    snapshotVersion: UUID().uuidString,
                    properties: props,
                    connectionPathIsWireless: activeSnapshot?.connectionPathIsWireless ?? false
                )
                statusMessage = "AirPlay settings updated and verified."
            }
        } catch let err as UserFacingError {
            activeError = err
            await errorLogStore.recordError(
                operation: "config.apply",
                deviceIdentifier: session.deviceId,
                error: err,
                diagnosticDetail: err.userMessage
            )
        } catch {
            let friendly = UserFacingError.unexpected(operation: "applying configuration changes")
            activeError = friendly
            await errorLogStore.recordError(
                operation: "config.apply",
                deviceIdentifier: session.deviceId,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func cancelPendingChanges() {
        pendingChangeSet = nil
        pendingAirPlayDraft = nil
    }
}
