import Foundation
import Observation
import AirPortCore
import AirPortWebCore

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
    public var devices: [AirPortBaseStation] = [] {
        didSet {
            let currentDevices = devices
            Task {
                await embeddedWebServer.updateDevices(currentDevices)
            }
        }
    }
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
    public var selectedFirmwarePackage: FirmwarePackage?
    public var isLoadingCatalog: Bool = false
    public var isDownloadingFirmware: Bool = false
    public var catalogStatusMessage: String?
    public var pendingChangeSet: PendingChangeSet?
    public var pendingActionKind: PendingActionKind?
    public var activeError: UserFacingError?
    public var statusMessage: String? {
        didSet {
            statusDismissTask?.cancel()
            statusDismissTask = nil
            guard let current = statusMessage, !current.isEmpty else { return }
            statusDismissTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    if self?.statusMessage == current {
                        self?.statusMessage = nil
                    }
                }
            }
        }
    }
    public var isLoading: Bool = false
    public var loadingMessage: String?
    public var showingConfigureOther: Bool = false
    public var showingAppSettings: Bool = false
    public var backgroundMonitoringEnabled: Bool = false {
        didSet { UserDefaults.standard.set(backgroundMonitoringEnabled, forKey: "com.tarmac.pref.backgroundMonitoring") }
    }
    public var autoConnectSavedDevices: Bool = true {
        didSet { UserDefaults.standard.set(autoConnectSavedDevices, forKey: "com.tarmac.pref.autoConnect") }
    }
    public var glassySidebarEnabled: Bool = true {
        didSet { UserDefaults.standard.set(glassySidebarEnabled, forKey: "com.tarmac.pref.glassySidebar") }
    }

    // Embedded Web UI settings (default port 3232, binds 0.0.0.0 by default)
    public var webUIEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(webUIEnabled, forKey: "com.tarmac.webui.enabled")
            if !webUIEnabled {
                // FR-023: disabling Web UI automatically disables background mode and login auto-start.
                backgroundSettings.applyWebUIGating(webUIEnabled: false)
                persistBackgroundSettings()
                loginItemStatusMessage = BackgroundRuntimeController.shared?.syncLoginItemRegistration(enabled: false)
                BackgroundRuntimeController.shared?.syncRuntimeState()
                Task { await stopEmbeddedWebUI() }
            } else {
                BackgroundRuntimeController.shared?.syncRuntimeState()
            }
        }
    }
    public var webUIPort: UInt16 = EmbeddedHTTPSServer.defaultPort {
        didSet { UserDefaults.standard.set(Int(webUIPort), forKey: "com.tarmac.webui.port") }
    }
    public var webUILocalhostOnly: Bool = false {
        didSet { UserDefaults.standard.set(webUILocalhostOnly, forKey: "com.tarmac.webui.localhostOnly") }
    }
    public var webUIHasPassword: Bool = false
    public var webUIRunningURL: URL?
    public var webUIIsStarting: Bool = false
    public var webUIStatusError: String?

    // Custom TLS certificate profile
    public var tlsProfile: TLSCertificateProfile = .automatic {
        didSet {
            if let data = try? JSONEncoder().encode(tlsProfile) {
                UserDefaults.standard.set(data, forKey: "com.tarmac.webui.tlsProfile")
            }
        }
    }
    public var tlsStatusError: String?

    // Background runtime settings (gated on webUIEnabled per FR-023)
    public var backgroundSettings: BackgroundRuntimeSettings = BackgroundRuntimeSettings() {
        didSet {
            persistBackgroundSettings()
            BackgroundRuntimeController.shared?.syncRuntimeState()
        }
    }
    public var loginItemStatusMessage: String?

    private let embeddedWebServer = EmbeddedHTTPSServer()
    private let tlsCertManager: TLSCertificateManaging = DefaultTLSCertificateManager()
    private var lastPKCS12Passphrase: SecretValue?

    public enum PendingActionKind {
        case airPlay(AirPlayConfiguration)
        case coreConfig
        case advancedConfig
        case rawEdit
        case restart
        case restoreDefaults
        case flashFirmware(FirmwarePackage, FirmwareVerificationResult)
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
    private let knownDeviceStore: KnownDeviceStore
    public let errorLogStore: FileErrorLogStore
    private let logScheduler: LogCleanupScheduler
    private let backgroundMonitor: BackgroundMonitor

    private var discoveryTask: Task<Void, Never>?
    private var statusDismissTask: Task<Void, Never>?
    private var autoConnectAttemptedIDs: Set<String> = []
    private var isAutoConnecting: Bool = false

    public init(
        discoveryService: DiscoveryService? = nil,
        acpClient: ACPClient? = nil,
        credentialStore: CredentialStore? = nil,
        knownDeviceStore: KnownDeviceStore? = nil
    ) {
        let logStore = FileErrorLogStore()
        let safety = DefaultSafetyGuard()
        let client = acpClient ?? TCPACPClient(safetyGuard: safety, errorLogStore: logStore)
        self.errorLogStore = logStore
        self.safetyGuard = safety
        self.acpClient = client
        self.discoveryService = discoveryService ?? NetworkDiscoveryProvider()
        self.inspectionService = DefaultInspectionService(acpClient: client)
        self.airPlayService = DefaultAirPlayService(acpClient: client, safetyGuard: safety)
        self.configService = DefaultConfigurationService(acpClient: client, safetyGuard: safety)
        self.advancedService = DefaultAdvancedConfigurationService(acpClient: client, safetyGuard: safety)
        self.backupService = DefaultBackupService()
        self.firmwareService = DefaultFirmwareService(safetyGuard: safety)
        self.logScheduler = LogCleanupScheduler(logStore: logStore, intervalSeconds: 3600)
        self.backgroundMonitor = BackgroundMonitor(isEnabled: false)
        self.knownDeviceStore = knownDeviceStore ?? KnownDeviceStore()
        if UserDefaults.standard.object(forKey: "com.tarmac.pref.autoConnect") != nil {
            self.autoConnectSavedDevices = UserDefaults.standard.bool(forKey: "com.tarmac.pref.autoConnect")
        }
        if UserDefaults.standard.object(forKey: "com.tarmac.pref.glassySidebar") != nil {
            self.glassySidebarEnabled = UserDefaults.standard.bool(forKey: "com.tarmac.pref.glassySidebar")
        }
        if UserDefaults.standard.object(forKey: "com.tarmac.pref.backgroundMonitoring") != nil {
            self.backgroundMonitoringEnabled = UserDefaults.standard.bool(forKey: "com.tarmac.pref.backgroundMonitoring")
        }
        if let credentialStore {
            self.credentialStore = credentialStore
        } else {
            #if canImport(Security)
            self.credentialStore = KeychainCredentialStore()
            #else
            self.credentialStore = InMemoryCredentialStore()
            #endif
        }

        // Load persisted Web UI, TLS, and Background Mode settings.
        if UserDefaults.standard.object(forKey: "com.tarmac.webui.enabled") != nil {
            self.webUIEnabled = UserDefaults.standard.bool(forKey: "com.tarmac.webui.enabled")
        }
        let savedPort = UserDefaults.standard.integer(forKey: "com.tarmac.webui.port")
        if savedPort >= 1024 && savedPort <= 65535 {
            self.webUIPort = UInt16(savedPort)
        }
        if UserDefaults.standard.object(forKey: "com.tarmac.webui.localhostOnly") != nil {
            self.webUILocalhostOnly = UserDefaults.standard.bool(forKey: "com.tarmac.webui.localhostOnly")
        }
        if let data = UserDefaults.standard.data(forKey: "com.tarmac.webui.tlsProfile"),
           let decoded = try? JSONDecoder().decode(TLSCertificateProfile.self, from: data) {
            self.tlsProfile = decoded
        }
        if let data = UserDefaults.standard.data(forKey: "com.tarmac.bg.settings"),
           var decoded = try? JSONDecoder().decode(BackgroundRuntimeSettings.self, from: data) {
            decoded.applyWebUIGating(webUIEnabled: self.webUIEnabled)
            self.backgroundSettings = decoded
        }
        if let savedWebPW = try? self.credentialStore.load(forDevice: CredentialKind.webUIAccountID, kind: .webUIAdmin),
           !savedWebPW.isEmpty {
            self.webUIHasPassword = true
        }
        if self.webUIEnabled && self.webUIHasPassword {
            Task { @MainActor [weak self] in
                await self?.startEmbeddedWebUI()
            }
        }
    }

    private func persistBackgroundSettings() {
        if let data = try? JSONEncoder().encode(backgroundSettings) {
            UserDefaults.standard.set(data, forKey: "com.tarmac.bg.settings")
        }
    }

    public func saveWebUIPassword(_ password: String) {
        let trimmed = password
        guard !trimmed.isEmpty else {
            webUIStatusError = "Enter a non-empty password to protect the embedded Web UI."
            return
        }
        do {
            try credentialStore.save(password: SecretValue(trimmed), forDevice: CredentialKind.webUIAccountID, kind: .webUIAdmin)
            webUIHasPassword = true
            webUIStatusError = nil
            statusMessage = "Web UI access password saved to Keychain."
        } catch {
            webUIStatusError = "Unable to save the Web UI password to Keychain."
        }
    }

    public func startEmbeddedWebUI() async {
        webUIStatusError = nil
        guard let password = try? credentialStore.load(forDevice: CredentialKind.webUIAccountID, kind: .webUIAdmin),
              !password.isEmpty else {
            webUIHasPassword = false
            webUIStatusError = UserFacingError.webUIPasswordRequired().userMessage
            return
        }
        webUIHasPassword = true
        webUIIsStarting = true
        defer { webUIIsStarting = false }

        do {
            try EmbeddedHTTPSServer.validatePort(webUIPort)
            let bindHost = webUILocalhostOnly ? "127.0.0.1" : "0.0.0.0"
            let url = try await embeddedWebServer.start(
                bindHost: bindHost,
                port: webUIPort,
                adminPassword: password,
                tlsProfile: tlsProfile,
                pkcs12Passphrase: lastPKCS12Passphrase,
                devices: devices
            )
            webUIRunningURL = url
            if tlsProfile.mode == .automaticSelfSigned {
                if let autoIdentity = try? tlsCertManager.loadOrCreateAutomaticIdentity() {
                    tlsProfile = TLSCertificateProfile(
                        mode: .automaticSelfSigned,
                        subjectSummary: autoIdentity.subjectSummary,
                        expiresAt: autoIdentity.expiresAt,
                        validationState: .valid
                    )
                }
            }
            if !webUIEnabled {
                webUIEnabled = true
            }
            BackgroundRuntimeController.shared?.syncRuntimeState()
            statusMessage = "Embedded Web UI running at \(url.absoluteString)."
        } catch let err as UserFacingError {
            webUIRunningURL = nil
            webUIStatusError = "\(err.userMessage) \(err.nextStep)"
            await errorLogStore.recordError(
                operation: "webui.start",
                deviceIdentifier: "localhost:\(webUIPort)",
                error: err,
                diagnosticDetail: err.code
            )
            BackgroundRuntimeController.shared?.syncRuntimeState()
        } catch {
            webUIRunningURL = nil
            let friendly = UserFacingError.unexpected(operation: "starting the embedded Web UI")
            webUIStatusError = friendly.userMessage
            await errorLogStore.recordError(
                operation: "webui.start",
                deviceIdentifier: "localhost:\(webUIPort)",
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
            BackgroundRuntimeController.shared?.syncRuntimeState()
        }
    }

    public func stopEmbeddedWebUI() async {
        await embeddedWebServer.stop()
        webUIRunningURL = nil
        BackgroundRuntimeController.shared?.syncRuntimeState()
    }

    public func restartEmbeddedWebUIIfRunning() async {
        guard webUIRunningURL != nil else { return }
        await startEmbeddedWebUI()
    }

    public func applyCustomPEMCertificate(certURL: URL, keyURL: URL) async {
        tlsStatusError = nil
        do {
            let validated = try tlsCertManager.validatePEMPair(certificateURL: certURL, privateKeyURL: keyURL)
            tlsProfile = TLSCertificateProfile(
                mode: .customPEM,
                certificatePath: certURL.path,
                privateKeyPath: keyURL.path,
                subjectSummary: validated.subjectSummary,
                expiresAt: validated.expiresAt,
                validationState: .valid
            )
            lastPKCS12Passphrase = nil
            statusMessage = "Custom PEM certificate verified and activated."
            await restartEmbeddedWebUIIfRunning()
        } catch let err as UserFacingError {
            tlsStatusError = "\(err.userMessage) \(err.nextStep)"
            await errorLogStore.recordError(
                operation: "webui.tls.pem",
                deviceIdentifier: "local-webui",
                error: err,
                diagnosticDetail: err.code
            )
        } catch {
            let friendly = UserFacingError.tlsInvalidFormat(reason: "Unable to validate the selected PEM certificate and key.")
            tlsStatusError = friendly.userMessage
            await errorLogStore.recordError(
                operation: "webui.tls.pem",
                deviceIdentifier: "local-webui",
                error: friendly,
                diagnosticDetail: "PEM validation error"
            )
        }
    }

    public func applyCustomPKCS12Certificate(bundleURL: URL, passphrase: String) async {
        tlsStatusError = nil
        let secret = passphrase.isEmpty ? nil : SecretValue(passphrase)
        do {
            let validated = try tlsCertManager.validatePKCS12(bundleURL: bundleURL, passphrase: secret)
            tlsProfile = TLSCertificateProfile(
                mode: .customPKCS12,
                pkcs12Path: bundleURL.path,
                subjectSummary: validated.subjectSummary,
                expiresAt: validated.expiresAt,
                validationState: .valid
            )
            lastPKCS12Passphrase = secret
            statusMessage = "Custom PKCS#12 certificate verified and activated."
            await restartEmbeddedWebUIIfRunning()
        } catch let err as UserFacingError {
            tlsStatusError = "\(err.userMessage) \(err.nextStep)"
            await errorLogStore.recordError(
                operation: "webui.tls.pkcs12",
                deviceIdentifier: "local-webui",
                error: err,
                diagnosticDetail: err.code
            )
        } catch {
            let friendly = UserFacingError.tlsInvalidFormat(reason: "Unable to validate the selected PKCS#12 bundle.")
            tlsStatusError = friendly.userMessage
            await errorLogStore.recordError(
                operation: "webui.tls.pkcs12",
                deviceIdentifier: "local-webui",
                error: friendly,
                diagnosticDetail: "PKCS12 validation error"
            )
        }
    }

    public func revertToAutomaticTLSCertificate() async {
        tlsStatusError = nil
        lastPKCS12Passphrase = nil
        if let auto = try? tlsCertManager.loadOrCreateAutomaticIdentity() {
            tlsProfile = TLSCertificateProfile(
                mode: .automaticSelfSigned,
                subjectSummary: auto.subjectSummary,
                expiresAt: auto.expiresAt,
                validationState: .valid
            )
        } else {
            tlsProfile = .automatic
        }
        statusMessage = "Reverted to automatic self-signed TLS certificate."
        await restartEmbeddedWebUIIfRunning()
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        guard webUIEnabled else {
            backgroundSettings.applyWebUIGating(webUIEnabled: false)
            loginItemStatusMessage = BackgroundRuntimeController.shared?.syncLoginItemRegistration(enabled: false)
            return
        }
        backgroundSettings.launchAtLogin = enabled
        loginItemStatusMessage = BackgroundRuntimeController.shared?.syncLoginItemRegistration(enabled: enabled)
    }

    public var selectedDevice: AirPortBaseStation? {
        devices.first { $0.id == selectedDeviceID }
    }

    public func isAuthenticated(for station: AirPortBaseStation) -> Bool {
        guard let session = activeSession else { return false }
        if session.deviceId == station.id { return true }
        if let sMAC = session.macAddress.flatMap({ AirPortBaseStation.normalizeMAC($0) }),
           let dMAC = station.macAddress.flatMap({ AirPortBaseStation.normalizeMAC($0) }),
           sMAC == dMAC {
            return true
        }
        if session.host == station.ipAddress { return true }
        if let host = station.hostname, session.host == host { return true }
        return false
    }

    public func preferredHost(for station: AirPortBaseStation?) -> String {
        guard let station else { return "" }
        if let known = knownDeviceStore.host(forDeviceID: station.id), !known.isEmpty {
            return known
        }
        if let mac = station.macAddress, let known = knownDeviceStore.host(forDeviceID: mac), !known.isEmpty {
            return known
        }
        return station.ipAddress
    }

    public func savedPassword(for station: AirPortBaseStation?) -> SecretValue? {
        guard let station else { return nil }
        var candidates: [String] = [station.id]
        if let mac = station.macAddress, !mac.isEmpty {
            candidates.append(mac)
        }
        if let knownHost = knownDeviceStore.host(forDeviceID: station.id), !knownHost.isEmpty {
            candidates.append(knownHost)
            candidates.append("direct::\(knownHost)")
        }
        if !station.ipAddress.isEmpty {
            candidates.append(station.ipAddress)
            candidates.append("direct::\(station.ipAddress)")
        }

        for candidate in candidates {
            if let secret = try? credentialStore.load(forDevice: candidate, kind: .baseStation) {
                return secret
            }
        }
        return nil
    }

    public func clearAllSavedCredentials() {
        for deviceID in knownDeviceStore.rememberedDeviceIDs() {
            if let host = knownDeviceStore.host(forDeviceID: deviceID) {
                try? credentialStore.delete(forDevice: host, kind: .baseStation)
                try? credentialStore.delete(forDevice: "direct::\(host)", kind: .baseStation)
            }
            try? credentialStore.delete(forDevice: deviceID, kind: .baseStation)
            knownDeviceStore.removeRememberedHost(forDeviceID: deviceID)
        }
        for device in devices {
            try? credentialStore.delete(forDevice: device.id, kind: .baseStation)
            if let mac = device.macAddress {
                try? credentialStore.delete(forDevice: mac, kind: .baseStation)
            }
            try? credentialStore.delete(forDevice: device.ipAddress, kind: .baseStation)
            try? credentialStore.delete(forDevice: "direct::\(device.ipAddress)", kind: .baseStation)
        }
        autoConnectAttemptedIDs.removeAll()
        statusMessage = "Cleared all saved base station passwords from Keychain."
    }

    public func clearErrorLogs() async {
        let logFile = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/AirPortExpress/errors.jsonl")
        try? FileManager.default.removeItem(at: logFile)
        statusMessage = "Cleared redacted backend error logs."
    }

    public func autoAuthenticateIfPossible(for station: AirPortBaseStation) async {
        guard autoConnectSavedDevices,
              activeSession?.deviceId != station.id,
              !autoConnectAttemptedIDs.contains(station.id),
              !isLoading,
              !isAutoConnecting else {
            return
        }
        guard let secret = savedPassword(for: station) else {
            return
        }
        autoConnectAttemptedIDs.insert(station.id)
        isAutoConnecting = true
        defer { isAutoConnecting = false }

        let targetHost = preferredHost(for: station)
        await connectDirect(host: targetHost, password: secret.unsafeRawValue, rememberInKeychain: true)

        if activeSession == nil, targetHost != station.ipAddress, !station.ipAddress.isEmpty {
            await connectDirect(host: station.ipAddress, password: secret.unsafeRawValue, rememberInKeychain: true)
        }
    }

    private func attemptRememberedAutoConnectIfNeeded() async {
        guard autoConnectSavedDevices, activeSession == nil, !isLoading, !isAutoConnecting else { return }
        if let selected = selectedDevice {
            await autoAuthenticateIfPossible(for: selected)
            return
        }
        for deviceID in knownDeviceStore.rememberedDeviceIDs() {
            guard !autoConnectAttemptedIDs.contains(deviceID),
                  let host = knownDeviceStore.host(forDeviceID: deviceID),
                  !host.isEmpty else {
                continue
            }
            let secret = (try? credentialStore.load(forDevice: deviceID, kind: .baseStation))
                ?? (try? credentialStore.load(forDevice: host, kind: .baseStation))
                ?? (try? credentialStore.load(forDevice: "direct::\(host)", kind: .baseStation))
            guard let secret else { continue }
            autoConnectAttemptedIDs.insert(deviceID)
            isAutoConnecting = true
            defer { isAutoConnecting = false }
            await connectDirect(host: host, password: secret.unsafeRawValue, rememberInKeychain: true)
            if activeSession != nil {
                return
            }
        }
    }

    public func startDiscovery() {
        discoveryTask?.cancel()
        discoveryTask = Task { [weak self] in
            guard let self else { return }
            await self.logScheduler.start()
            if self.devices.isEmpty {
                await self.attemptRememberedAutoConnectIfNeeded()
            }
            for await found in self.discoveryService.discoverBaseStations() {
                let merged = AirPortBaseStation.mergeDiscovered(
                    found,
                    existing: self.devices,
                    activeDeviceId: self.activeSession?.deviceId,
                    activeMAC: self.activeSession?.macAddress,
                    activeHost: self.activeSession?.host
                )
                self.devices = merged
                if let currentID = self.selectedDeviceID, !merged.contains(where: { $0.id == currentID }) {
                    self.selectedDeviceID = merged.first?.id
                } else if self.selectedDeviceID == nil, let first = merged.first {
                    self.selectedDeviceID = first.id
                }
                if let selected = self.selectedDevice, !self.isAuthenticated(for: selected) {
                    await self.autoAuthenticateIfPossible(for: selected)
                }
                let alerts = await self.backgroundMonitor.evaluate(stations: merged)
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
        loadingMessage = "Connecting to base station..."
        defer {
            isLoading = false
            loadingMessage = nil
        }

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

            let props = try await acpClient.readProperties(session: session)
            let name = { if case let .string(s) = props[ACPPropertyKey.baseStationName], !s.isEmpty { return s }; return station.name }()
            let fw = { if case let .string(s) = props[ACPPropertyKey.firmwareVersion], !s.isEmpty { return s }; return session.firmwareVersion }()
            let speaker: String? = { if case let .string(s) = props[ACPPropertyKey.airPlaySpeakerName], !s.isEmpty { return s }; return nil }()
            let homeKit: Bool = { if case let .bool(b) = props[ACPPropertyKey.homeKitManaged] { return b }; return false }()
            let path: ConnectionPath = {
                if case let .uint32(mode) = props[ACPPropertyKey.wirelessMode] {
                    switch mode {
                    case WirelessNetworkMode.off.rawValue, WirelessNetworkMode.create.rawValue: return .ethernet
                    case WirelessNetworkMode.joinClient.rawValue: return .wifiClient
                    case WirelessNetworkMode.extend.rawValue: return .wifiExtend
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

            let finalDeviceID: String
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
                finalDeviceID = merged.id
                activeSession = ACPSession(
                    deviceId: merged.id,
                    host: session.host,
                    port: session.port,
                    modelIdentifier: session.modelIdentifier,
                    firmwareVersion: session.firmwareVersion,
                    macAddress: session.macAddress,
                    headerKey: session.headerKey,
                    password: session.password,
                    openedAt: session.openedAt
                )
            } else {
                devices.append(refreshed)
                selectedDeviceID = refreshed.id
                finalDeviceID = refreshed.id
            }

            let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
            if rememberInKeychain {
                try credentialStore.save(password: secret, forDevice: finalDeviceID, kind: .baseStation)
                if let mac = session.macAddress, mac != finalDeviceID {
                    try credentialStore.save(password: secret, forDevice: mac, kind: .baseStation)
                }
                if !trimmedHost.isEmpty && trimmedHost != finalDeviceID {
                    try credentialStore.save(password: secret, forDevice: trimmedHost, kind: .baseStation)
                }
                knownDeviceStore.recordRememberedHost(trimmedHost, forDeviceID: finalDeviceID)
            } else {
                try? credentialStore.delete(forDevice: finalDeviceID, kind: .baseStation)
                try? credentialStore.delete(forDevice: station.id, kind: .baseStation)
                if let mac = session.macAddress {
                    try? credentialStore.delete(forDevice: mac, kind: .baseStation)
                }
                if !trimmedHost.isEmpty {
                    try? credentialStore.delete(forDevice: trimmedHost, kind: .baseStation)
                }
                knownDeviceStore.removeRememberedHost(forDeviceID: finalDeviceID)
            }

            activeSnapshot = DeviceConfigurationSnapshot(
                deviceId: finalDeviceID,
                snapshotVersion: UUID().uuidString,
                properties: props,
                connectionPathIsWireless: refreshed.connectionPath == .wifiClient || refreshed.connectionPath == .wifiExtend
            )
            airPlayConfig = DefaultAirPlayService.decodeAirPlayConfig(from: props)
            coreConfig = DefaultConfigurationService.decodeCoreConfig(from: props)
            coreConfig.baseStation.rememberPasswordInOSStore = rememberInKeychain
            advancedConfig = DefaultAdvancedConfigurationService.decodeAdvancedConfig(from: props)
            connectedClients = []
            airPlayDiagnostics = try await discoveryService.inspectAirPlayDiagnostics(for: refreshed)
            showingConfigureOther = false
            statusMessage = "Connected to \(refreshed.name)."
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
        statusMessage = nil
        guard let snapshot = activeSnapshot else {
            activeError = UserFacingError.invalidInput(field: "Session", reason: "Connect and authenticate with this base station before reviewing changes.")
            return
        }
        do {
            let changeSet = try await airPlayService.stageAirPlayUpdate(current: snapshot, proposed: proposed)
            if changeSet.diffs.isEmpty {
                statusMessage = "No AirPlay settings have changed."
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
        statusMessage = nil
        guard let snapshot = activeSnapshot else {
            activeError = UserFacingError.invalidInput(field: "Session", reason: "Connect and authenticate with this base station before reviewing changes.")
            return
        }
        do {
            let changeSet = try await configService.stageCoreUpdate(current: snapshot, proposed: coreConfig)
            if changeSet.diffs.isEmpty {
                if let session = activeSession {
                    if !coreConfig.baseStation.rememberPasswordInOSStore {
                        try? credentialStore.delete(forDevice: session.deviceId, kind: .baseStation)
                        if let mac = session.macAddress {
                            try? credentialStore.delete(forDevice: mac, kind: .baseStation)
                        }
                        try? credentialStore.delete(forDevice: session.host, kind: .baseStation)
                        knownDeviceStore.removeRememberedHost(forDeviceID: session.deviceId)
                        statusMessage = "Removed the saved Keychain password for this device."
                        return
                    }
                }
                statusMessage = "No settings have changed since the last read."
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
        statusMessage = nil
        guard let snapshot = activeSnapshot else {
            activeError = UserFacingError.invalidInput(field: "Session", reason: "Connect and authenticate with this base station before reviewing changes.")
            return
        }
        do {
            let changeSet = try await advancedService.stageAdvancedUpdate(current: snapshot, proposed: advancedConfig)
            if changeSet.diffs.isEmpty {
                statusMessage = "No advanced settings have changed since the last read."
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

    public func selectCatalogFirmware(_ package: FirmwarePackage, for station: AirPortBaseStation) async {
        activeError = nil
        selectedFirmwarePackage = package
        firmwareVerification = nil
        isDownloadingFirmware = true
        isLoading = true
        loadingMessage = "Downloading and verifying firmware \(package.version)..."
        defer {
            isDownloadingFirmware = false
            isLoading = false
            loadingMessage = nil
        }

        do {
            let downloaded = try await firmwareService.download(package: package)
            selectedFirmwarePackage = downloaded
            let result = try await firmwareService.verify(package: downloaded, for: station)
            firmwareVerification = result
            statusMessage = result.verificationSummary
        } catch let err as UserFacingError {
            activeError = err
            await errorLogStore.recordError(
                operation: "firmware.download",
                deviceIdentifier: station.modelIdentifier,
                error: err,
                diagnosticDetail: err.userMessage
            )
        } catch {
            let friendly = UserFacingError.firmwareVerificationFailed(reason: "Unable to download and verify the selected firmware.")
            activeError = friendly
            await errorLogStore.recordError(
                operation: "firmware.download",
                deviceIdentifier: station.modelIdentifier,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func selectLocalFirmwareFile(url: URL, for station: AirPortBaseStation) async {
        activeError = nil
        isDownloadingFirmware = true
        isLoading = true
        loadingMessage = "Verifying local firmware file..."
        defer {
            isDownloadingFirmware = false
            isLoading = false
            loadingMessage = nil
        }

        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let data = try Data(contentsOf: url)
            let digest = ACPCrypto.sha256Hex(data)
            let versionName = url.deletingPathExtension().lastPathComponent
            let package = FirmwarePackage(
                source: .localFile(url),
                targetModelIdentifier: station.modelIdentifier,
                version: versionName,
                sha256Digest: digest,
                sizeBytes: Int64(data.count),
                rawData: data
            )
            selectedFirmwarePackage = package
            let result = try await firmwareService.verify(package: package, for: station)
            firmwareVerification = result
            if result.isModelCompatible && result.isIntegrityVerified {
                statusMessage = result.verificationSummary
            } else {
                statusMessage = nil
                activeError = UserFacingError.firmwareVerificationFailed(reason: result.verificationSummary)
            }
        } catch {
            let friendly = UserFacingError.firmwareVerificationFailed(reason: "Unable to read the selected local firmware file.")
            activeError = friendly
            await errorLogStore.recordError(
                operation: "firmware.local",
                deviceIdentifier: station.modelIdentifier,
                error: friendly,
                diagnosticDetail: String(describing: error)
            )
        }
    }

    public func stageFirmwareFlash(for station: AirPortBaseStation) async {
        guard let package = selectedFirmwarePackage,
              let verification = firmwareVerification,
              verification.isModelCompatible,
              verification.isIntegrityVerified else {
            activeError = UserFacingError.firmwareVerificationFailed(reason: "Select and verify a compatible firmware version before installing.")
            return
        }
        let token: String
        if let existingToken = verification.confirmationToken {
            token = existingToken
        } else {
            token = await safetyGuard.mintToken(forDevice: station.id, action: .flashFirmware)
        }
        let verifiedWithToken = FirmwareVerificationResult(
            isModelCompatible: verification.isModelCompatible,
            isIntegrityVerified: verification.isIntegrityVerified,
            sha256Digest: verification.sha256Digest,
            verificationSummary: verification.verificationSummary,
            confirmationToken: token
        )
        pendingActionKind = .flashFirmware(package, verifiedWithToken)
        pendingChangeSet = PendingChangeSet(
            deviceId: station.id,
            baseSnapshotVersion: activeSnapshot?.snapshotVersion ?? "none",
            diffs: [
                ConfigurationDiffItem(
                    section: "Firmware",
                    fieldKey: "fwVs",
                    fieldLabel: "Firmware Version",
                    oldDisplayValue: station.firmwareVersion,
                    newDisplayValue: package.version
                )
            ],
            warnings: [
                SafetyWarning(
                    code: "FIRMWARE_FLASH_WARNING",
                    level: .critical,
                    title: "Do Not Disconnect Power During Firmware Install",
                    message: "Interrupting power while installing firmware \(package.version) can permanently damage this base station."
                )
            ],
            confirmationToken: token,
            expiresAt: Date().addingTimeInterval(300)
        )
    }

    public func confirmPendingChanges() async {
        guard let changeSet = pendingChangeSet, let kind = pendingActionKind, let session = activeSession else {
            cancelPendingChanges()
            return
        }

        // Dismiss confirmation sheet immediately so the main window shows the live progress spinner.
        cancelPendingChanges()
        isLoading = true
        loadingMessage = "Applying changes to base station..."
        defer {
            isLoading = false
            loadingMessage = nil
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
                loadingMessage = "Sending restart command to base station..."
                try await acpClient.restart(session: session, confirmationToken: changeSet.confirmationToken)
                statusMessage = "Restart command sent to base station."
            case .restoreDefaults:
                loadingMessage = "Sending factory reset command to base station..."
                try await acpClient.restoreDefaults(session: session, confirmationToken: changeSet.confirmationToken)
                statusMessage = "Factory reset command sent to base station."
            case .flashFirmware(let package, let verification):
                loadingMessage = "Installing verified firmware \(package.version)..."
                try await firmwareService.flash(
                    session: session,
                    package: package,
                    verification: verification,
                    confirmationToken: changeSet.confirmationToken,
                    progress: { _ in }
                )
                statusMessage = "Firmware \(package.version) verified and staged for installation."
                return
            }

            if case .restart = kind {
                return
            }
            if case .restoreDefaults = kind {
                return
            }
            loadingMessage = "Waiting for base station to finish applying changes..."
            var refreshedProps: [String: ACPPropertyValue]?
            for attempt in 0..<3 {
                if attempt > 0 {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                }
                if let props = try? await acpClient.readProperties(session: session) {
                    refreshedProps = props
                    break
                }
            }
            if let props = refreshedProps {
                activeSnapshot = DeviceConfigurationSnapshot(
                    deviceId: session.deviceId,
                    snapshotVersion: UUID().uuidString,
                    properties: props,
                    connectionPathIsWireless: activeSnapshot?.connectionPathIsWireless ?? false
                )
                airPlayConfig = DefaultAirPlayService.decodeAirPlayConfig(from: props)
                coreConfig = DefaultConfigurationService.decodeCoreConfig(from: props)
                advancedConfig = DefaultAdvancedConfigurationService.decodeAdvancedConfig(from: props)
                if let idx = devices.firstIndex(where: { isAuthenticated(for: $0) }) {
                    let existing = devices[idx]
                    let updatedName = coreConfig.baseStation.name.isEmpty ? existing.name : coreConfig.baseStation.name
                    let updatedSpeaker = airPlayConfig.speakerName.isEmpty ? existing.airPlaySpeakerName : airPlayConfig.speakerName
                    devices[idx] = AirPortBaseStation(
                        id: existing.id,
                        name: updatedName,
                        modelIdentifier: existing.modelIdentifier,
                        ipAddress: existing.ipAddress,
                        hostname: existing.hostname,
                        macAddress: existing.macAddress,
                        firmwareVersion: existing.firmwareVersion,
                        airPlaySpeakerName: updatedSpeaker,
                        connectionPath: existing.connectionPath,
                        warnings: existing.warnings,
                        isHomeKitManaged: existing.isHomeKitManaged
                    )
                }
            } else {
                statusMessage = "Settings saved. Base station is applying changes..."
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
        pendingActionKind = nil
    }
}
