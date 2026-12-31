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
    public var coreConfig: CoreConfigurationSnapshot = CoreConfigurationSnapshot()
    public var auxiliaryConfig: AuxiliaryHardwareConfiguration = AuxiliaryHardwareConfiguration()
    public var advancedConfig: AdvancedConfiguration = AdvancedConfiguration()
    public var airPlayDiagnostics: AirPlayEndpointDiagnostics?
    public var deviceLogs: [String] = []
    public var firmwareVerification: FirmwareVerificationResult?
    public var firmwareCatalog: [FirmwarePackage] = []
    public var isLoadingCatalog: Bool = false
    public var catalogStatusMessage: String?
    public var pendingChangeSet: PendingChangeSet?
    public var pendingActionKind: PendingActionKind?
    public var activeError: UserFacingError?
    public var statusMessage: String?
    public var isLoading: Bool = false
    public var showingConfigureOther: Bool = false
    public var backgroundMonitoringEnabled: Bool = false

    public enum PendingActionKind {
        case airPlay(AirPlayConfiguration)
        case coreConfig
        case advancedConfig
        case rawEdit
        case restart
        case restoreDefaults
    }

    private let discoveryService: DiscoveryService
    private let safetyGuard: SafetyGuard
    private let acpClient: ACPClient
    private let inspectionService: InspectionService
    private let airPlayService: AirPlayService
    private let configService: ConfigurationService
    private let advancedService: AdvancedConfigurationService
    private let backupService: BackupService
    private let firmwareService: FirmwareService
    private let credentialStore: CredentialStore
    public let errorLogStore: FileErrorLogStore
    private let logScheduler: LogCleanupScheduler
    private let backgroundMonitor: BackgroundMonitor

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
        self.configService = DefaultConfigurationService(acpClient: client, safetyGuard: safety)
        self.advancedService = DefaultAdvancedConfigurationService(acpClient: client, safetyGuard: safety)
        self.backupService = DefaultBackupService()
        self.firmwareService = DefaultFirmwareService(safetyGuard: safety)
        self.logScheduler = LogCleanupScheduler(logStore: logStore, intervalSeconds: 3600)
        self.backgroundMonitor = BackgroundMonitor(isEnabled: false)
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
            await self.logScheduler.start()
            for await found in self.discoveryService.discoverBaseStations() {
                self.devices = found
                if self.selectedDeviceID == nil, let first = found.first {
                    self.selectedDeviceID = first.id
                }
                let alerts = await self.backgroundMonitor.evaluate(stations: found)
                if let firstAlert = alerts.first {
                    self.statusMessage = firstAlert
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

    public func loadDeviceLogs() async {
        guard let session = activeSession else { return }
        do {
            deviceLogs = try await advancedService.readDeviceLogs(session: session)
        } catch {
            let friendly = (error as? UserFacingError) ?? .unexpected(operation: "reading device logs")
            activeError = friendly
            await errorLogStore.recordError(
                operation: "advanced.logs",
                deviceIdentifier: session.deviceId,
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

            let props = try await acpClient.readProperties(session: session)
            let name = { if case let .string(s) = props[ACPPropertyKey.baseStationName], !s.isEmpty { return s }; return station.name }()
            let fw = { if case let .string(s) = props[ACPPropertyKey.firmwareVersion], !s.isEmpty { return s }; return session.firmwareVersion }()
            let speaker: String? = { if case let .string(s) = props[ACPPropertyKey.airPlaySpeakerName], !s.isEmpty { return s }; return nil }()
            let homeKit: Bool = { if case let .bool(b) = props[ACPPropertyKey.homeKitManaged] { return b }; return false }()
            let path: ConnectionPath = {
                if case let .uint32(mode) = props[ACPPropertyKey.wirelessMode] {
                    switch mode {
                    case 0: return .ethernet
                    case 2: return .wifiClient
                    case 3: return .wifiExtend
                    default: return .unknown
                    }
                }
                return .unknown
            }()

            let refreshed = AirPortBaseStation(
                id: session.deviceId,
                name: name,
                modelIdentifier: session.modelIdentifier,
                ipAddress: station.ipAddress,
                hostname: station.hostname,
                macAddress: session.macAddress,
                firmwareVersion: fw,
                airPlaySpeakerName: speaker,
                connectionPath: path,
                isHomeKitManaged: homeKit
            )

            if let idx = devices.firstIndex(where: {
                $0.id == refreshed.id ||
                ($0.macAddress != nil && $0.macAddress == refreshed.macAddress) ||
                $0.ipAddress == refreshed.ipAddress
            }) {
                let existing = devices[idx]
                let merged = AirPortBaseStation(
                    id: existing.id,
                    name: refreshed.name,
                    modelIdentifier: refreshed.modelIdentifier,
                    ipAddress: station.ipAddress,
                    hostname: existing.hostname ?? refreshed.hostname,
                    macAddress: refreshed.macAddress ?? existing.macAddress,
                    firmwareVersion: refreshed.firmwareVersion,
                    airPlaySpeakerName: refreshed.airPlaySpeakerName ?? existing.airPlaySpeakerName,
                    connectionPath: refreshed.connectionPath,
                    warnings: refreshed.warnings,
                    isHomeKitManaged: refreshed.isHomeKitManaged
                )
                devices[idx] = merged
                selectedDeviceID = merged.id
                activeSession = ACPSession(
                    deviceId: merged.id,
                    host: session.host,
                    port: session.port,
                    modelIdentifier: session.modelIdentifier,
                    firmwareVersion: session.firmwareVersion,
                    macAddress: session.macAddress,
                    headerKey: session.headerKey,
                    openedAt: session.openedAt
                )
            } else {
                devices.append(refreshed)
                selectedDeviceID = refreshed.id
            }

            activeSnapshot = DeviceConfigurationSnapshot(
                deviceId: selectedDeviceID ?? refreshed.id,
                snapshotVersion: UUID().uuidString,
                properties: props,
                connectionPathIsWireless: refreshed.connectionPath == .wifiClient || refreshed.connectionPath == .wifiExtend
            )
            airPlayConfig = DefaultAirPlayService.decodeAirPlayConfig(from: props)
            coreConfig = DefaultConfigurationService.decodeCoreConfig(from: props)
            advancedConfig = DefaultAdvancedConfigurationService.decodeAdvancedConfig(from: props)
            connectedClients = []
            airPlayDiagnostics = try await discoveryService.inspectAirPlayDiagnostics(for: refreshed)
            showingConfigureOther = false
            statusMessage = "Connected to \(refreshed.name) (read-only)."
        } catch let err as UserFacingError {
            activeError = err
            await errorLogStore.recordError(
                operation: "direct.connect",
                deviceIdentifier: host,
                error: err,
                diagnosticDetail: err.userMessage
            )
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
            pendingActionKind = .airPlay(proposed)
            pendingChangeSet = changeSet
        } catch let err as UserFacingError {
            activeError = err
        } catch {
            activeError = .unexpected(operation: "preparing AirPlay changes")
        }
    }

    public func stageCoreConfigUpdate() async {
        activeError = nil
        guard let snapshot = activeSnapshot else { return }
        do {
            let changeSet = try await configService.stageCoreUpdate(current: snapshot, proposed: coreConfig)
            if changeSet.diffs.isEmpty {
                statusMessage = "No configuration settings changed."
                return
            }
            pendingActionKind = .coreConfig
            pendingChangeSet = changeSet
        } catch let err as UserFacingError {
            activeError = err
        } catch {
            activeError = .unexpected(operation: "preparing configuration changes")
        }
    }

    public func stageAdvancedConfigUpdate() async {
        activeError = nil
        guard let snapshot = activeSnapshot else { return }
        do {
            let changeSet = try await advancedService.stageAdvancedUpdate(current: snapshot, proposed: advancedConfig)
            if changeSet.diffs.isEmpty {
                statusMessage = "No advanced settings changed."
                return
            }
            pendingActionKind = .advancedConfig
            pendingChangeSet = changeSet
        } catch let err as UserFacingError {
            activeError = err
        } catch {
            activeError = .unexpected(operation: "preparing advanced changes")
        }
    }

    public func stageRawEdit(key: String, value: ACPPropertyValue) async {
        activeError = nil
        guard let snapshot = activeSnapshot else { return }
        do {
            let changeSet = try await advancedService.stageRawPropertyEdit(current: snapshot, key: key, value: value)
            pendingActionKind = .rawEdit
            pendingChangeSet = changeSet
        } catch let err as UserFacingError {
            activeError = err
        } catch {
            activeError = .unexpected(operation: "preparing raw property edit")
        }
    }

    public func stageMaintenanceAction(_ action: SafetyAction, for station: AirPortBaseStation) async {
        let token = await safetyGuard.mintToken(forDevice: station.id, action: action)
        let title = action == .restart ? "Restart Base Station" : "Restore Factory Defaults"
        let msg = action == .restart
            ? "The device and its AirPlay audio service will be temporarily unavailable during restart."
            : "All custom settings will be erased and you will need to set up this base station again."
        pendingActionKind = action == .restart ? .restart : .restoreDefaults
        pendingChangeSet = PendingChangeSet(
            deviceId: station.id,
            baseSnapshotVersion: activeSnapshot?.snapshotVersion ?? "none",
            diffs: [],
            warnings: [SafetyWarning(code: action.rawValue, level: .critical, title: title, message: msg)],
            confirmationToken: token,
            expiresAt: Date().addingTimeInterval(300)
        )
    }

    public func exportBackup(format: BackupFormat, for station: AirPortBaseStation) async {
        guard let snapshot = activeSnapshot else { return }
        do {
            let backup = try backupService.exportBackup(
                snapshot: snapshot,
                modelIdentifier: station.modelIdentifier,
                firmwareVersion: station.firmwareVersion,
                format: format,
                sections: Set(BackupSection.allCases)
            )
            let target = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Downloads")
                .appendingPathComponent("\(station.name.replacingOccurrences(of: " ", with: "_")).\(backup.format.fileExtension)")
            try backup.payload.write(to: target, options: .atomic)
            statusMessage = "Exported backup to \(target.lastPathComponent)."
        } catch {
            let friendly = (error as? UserFacingError) ?? .unexpected(operation: "exporting configuration backup")
            activeError = friendly
            await errorLogStore.recordError(
                operation: "backup.export",
                deviceIdentifier: station.id,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func checkFirmwareCatalog(for station: AirPortBaseStation) async {
        activeError = nil
        isLoadingCatalog = true
        catalogStatusMessage = "Checking Apple's official firmware catalog..."
        defer { isLoadingCatalog = false }

        do {
            let catalog = try await firmwareService.fetchCatalog(for: station.modelIdentifier)
            firmwareCatalog = catalog
            if let newest = catalog.first {
                catalogStatusMessage = "Loaded \(catalog.count) firmware releases for \(station.modelDisplayName). Latest: \(newest.version)."
                statusMessage = catalogStatusMessage
            } else {
                catalogStatusMessage = "No catalog firmware entries available for \(station.modelDisplayName)."
            }
        } catch let err as UserFacingError {
            activeError = err
            catalogStatusMessage = err.userMessage
            await errorLogStore.recordError(
                operation: "firmware.catalog",
                deviceIdentifier: station.modelIdentifier,
                error: err,
                diagnosticDetail: err.userMessage
            )
        } catch {
            let friendly = UserFacingError.unexpected(operation: "checking firmware catalog")
            activeError = friendly
            catalogStatusMessage = friendly.userMessage
            await errorLogStore.recordError(
                operation: "firmware.catalog",
                deviceIdentifier: station.modelIdentifier,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func confirmPendingChanges() async {
        guard let changeSet = pendingChangeSet, let kind = pendingActionKind, let session = activeSession else {
            cancelPendingChanges()
            return
        }

        isLoading = true
        defer {
            isLoading = false
            cancelPendingChanges()
        }

        do {
            switch kind {
            case .airPlay(let draft):
                airPlayConfig = try await airPlayService.applyAirPlayUpdate(
                    session: session,
                    changeSet: changeSet,
                    proposed: draft,
                    confirmationToken: changeSet.confirmationToken
                )
                statusMessage = "AirPlay settings updated and verified."
            case .coreConfig:
                coreConfig = try await configService.applyCoreUpdate(
                    session: session,
                    changeSet: changeSet,
                    proposed: coreConfig,
                    confirmationToken: changeSet.confirmationToken
                )
                statusMessage = "Core configuration updated and verified."
            case .advancedConfig:
                advancedConfig = try await advancedService.applyAdvancedUpdate(
                    session: session,
                    changeSet: changeSet,
                    proposed: advancedConfig,
                    confirmationToken: changeSet.confirmationToken
                )
                statusMessage = "Advanced options updated and verified."
            case .rawEdit:
                statusMessage = "Raw property edit confirmed."
            case .restart:
                try await acpClient.restart(session: session, confirmationToken: changeSet.confirmationToken)
                statusMessage = "Restart command sent to base station."
            case .restoreDefaults:
                try await acpClient.restoreDefaults(session: session, confirmationToken: changeSet.confirmationToken)
                statusMessage = "Factory reset command sent to base station."
            }

            if case .restart = kind {
                return
            }
            if case .restoreDefaults = kind {
                return
            }
            let props = try await acpClient.readProperties(session: session)
            activeSnapshot = DeviceConfigurationSnapshot(
                deviceId: session.deviceId,
                snapshotVersion: UUID().uuidString,
                properties: props,
                connectionPathIsWireless: activeSnapshot?.connectionPathIsWireless ?? false
            )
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
        pendingActionKind = nil
    }
}
