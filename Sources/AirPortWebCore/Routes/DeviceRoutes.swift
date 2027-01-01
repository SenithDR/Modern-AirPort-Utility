import Foundation
import AirPortCore

public struct WebHTTPRequest: Sendable {
    public let method: String
    public let path: String
    public let headers: [String: String]
    public let body: Data
    public let clientIP: String

    public init(method: String, path: String, headers: [String: String] = [:], body: Data = Data(), clientIP: String = "127.0.0.1") {
        self.method = method.uppercased()
        self.path = path
        self.headers = headers
        self.body = body
        self.clientIP = clientIP
    }

    public var sessionCookie: String? {
        guard let cookieHeader = headers["Cookie"] ?? headers["cookie"] else { return nil }
        for part in cookieHeader.split(separator: ";") {
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("apx_session=") {
                return String(trimmed.dropFirst("apx_session=".count))
            }
        }
        return nil
    }
}

public struct WebHTTPResponse: Sendable {
    public let statusCode: Int
    public let headers: [String: String]
    public let body: Data

    public init(statusCode: Int, headers: [String: String] = ["Content-Type": "application/json"], body: Data = Data()) {
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
    }

    public static func jsonError(statusCode: Int, error: UserFacingError) -> WebHTTPResponse {
        struct Envelope: Encodable {
            struct Inner: Encodable {
                let code: String
                let userTitle: String
                let userMessage: String
                let nextStep: String
            }
            let error: Inner
        }
        let payload = (try? JSONEncoder().encode(
            Envelope(error: .init(code: error.code, userTitle: error.userTitle, userMessage: error.userMessage, nextStep: error.nextStep))
        )) ?? Data("{}".utf8)
        return WebHTTPResponse(statusCode: statusCode, headers: ["Content-Type": "application/json"], body: payload)
    }

    public static func jsonOK<T: Encodable>(_ value: T, extraHeaders: [String: String] = [:]) -> WebHTTPResponse {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let payload = (try? encoder.encode(value)) ?? Data("{}".utf8)
        var headers = ["Content-Type": "application/json"]
        for (k, v) in extraHeaders { headers[k] = v }
        return WebHTTPResponse(statusCode: 200, headers: headers, body: payload)
    }
}

private enum PendingWebDraft: Sendable {
    case airPlay(AirPlayConfiguration, PendingChangeSet)
    case core(CoreConfigurationSnapshot, PendingChangeSet)
    case advanced(AdvancedConfiguration, PendingChangeSet)
    case rawEdit(String, ACPPropertyValue, PendingChangeSet)
}

// MARK: - DTOs

private struct WebAirPlayDTO: Codable, Sendable {
    var isEnabled: Bool
    var speakerName: String
    var hasPassword: Bool
    var newPassword: String?
    var clearPassword: Bool
    var allowOverWAN: Bool
    var isHomeKitManaged: Bool

    init(from model: AirPlayConfiguration) {
        self.isEnabled = model.isEnabled
        self.speakerName = model.speakerName
        self.hasPassword = model.hasPassword
        self.newPassword = nil
        self.clearPassword = model.clearPassword
        self.allowOverWAN = model.allowOverWAN
        self.isHomeKitManaged = model.isHomeKitManaged
    }

    func toModel() -> AirPlayConfiguration {
        AirPlayConfiguration(
            isEnabled: isEnabled,
            speakerName: speakerName,
            hasPassword: hasPassword,
            newPassword: (newPassword?.isEmpty == false) ? SecretValue(newPassword!) : nil,
            clearPassword: clearPassword,
            allowOverWAN: allowOverWAN,
            isHomeKitManaged: isHomeKitManaged
        )
    }
}

private struct WebCoreDTO: Codable, Sendable {
    struct BaseStationDTO: Codable, Sendable {
        var name: String
        var newPassword: String?
        var allowSetupOverWAN: Bool
        var timeZoneIdentifier: String
        var ntpServer: String
        var saveDiagnosticsAndUsage: Bool
    }
    struct InternetDTO: Codable, Sendable {
        var connectionMethod: String
        var ipv4Address: String
        var subnetMask: String
        var routerAddress: String
        var dnsServers: [String]
        var domainName: String
        var pppoeAccountName: String
        var ipv6Mode: String
    }
    struct WirelessDTO: Codable, Sendable {
        var networkMode: UInt32
        var ssid: String
        var securityMode: String
        var passphrase: String?
        var separate5GHzNetworkName: String
        var guestNetworkEnabled: Bool
        var guestNetworkSSID: String
        var countryCode: String
        var hiddenNetwork: Bool
    }
    struct NetworkDTO: Codable, Sendable {
        var routerMode: UInt32
        var dhcpRangeStart: String
        var dhcpRangeEnd: String
        var dhcpLeaseMinutes: Int
        var natPMPEnabled: Bool
        var igmpSnoopingEnabled: Bool
        var dhcpReservationsCount: Int
        var portMappingsCount: Int
        var accessControlCount: Int
    }

    var baseStation: BaseStationDTO
    var internet: InternetDTO
    var wireless: WirelessDTO
    var network: NetworkDTO

    init(from core: CoreConfigurationSnapshot) {
        self.baseStation = BaseStationDTO(
            name: core.baseStation.name,
            newPassword: nil,
            allowSetupOverWAN: core.baseStation.allowSetupOverWAN,
            timeZoneIdentifier: core.baseStation.timeZoneIdentifier,
            ntpServer: core.baseStation.ntpServer,
            saveDiagnosticsAndUsage: core.baseStation.saveDiagnosticsAndUsage
        )
        self.internet = InternetDTO(
            connectionMethod: core.internet.connectionMethod.rawValue,
            ipv4Address: core.internet.ipv4Address,
            subnetMask: core.internet.subnetMask,
            routerAddress: core.internet.routerAddress,
            dnsServers: core.internet.dnsServers,
            domainName: core.internet.domainName,
            pppoeAccountName: core.internet.pppoeAccountName,
            ipv6Mode: core.internet.ipv6Mode.rawValue
        )
        self.wireless = WirelessDTO(
            networkMode: core.wireless.networkMode.rawValue,
            ssid: core.wireless.ssid,
            securityMode: core.wireless.securityMode.rawValue,
            passphrase: nil,
            separate5GHzNetworkName: core.wireless.separate5GHzNetworkName,
            guestNetworkEnabled: core.wireless.guestNetworkEnabled,
            guestNetworkSSID: core.wireless.guestNetworkSSID,
            countryCode: core.wireless.countryCode,
            hiddenNetwork: core.wireless.hiddenNetwork
        )
        self.network = NetworkDTO(
            routerMode: core.network.routerMode.rawValue,
            dhcpRangeStart: core.network.dhcpRangeStart,
            dhcpRangeEnd: core.network.dhcpRangeEnd,
            dhcpLeaseMinutes: core.network.dhcpLeaseMinutes,
            natPMPEnabled: core.network.natPMPEnabled,
            igmpSnoopingEnabled: core.network.igmpSnoopingEnabled,
            dhcpReservationsCount: core.network.dhcpReservations.count,
            portMappingsCount: core.network.portMappings.count,
            accessControlCount: core.network.accessControlEntries.count
        )
    }

    func toModel(existing: CoreConfigurationSnapshot) -> CoreConfigurationSnapshot {
        var copy = existing
        copy.baseStation.name = baseStation.name
        copy.baseStation.newPassword = (baseStation.newPassword?.isEmpty == false) ? SecretValue(baseStation.newPassword!) : nil
        copy.baseStation.allowSetupOverWAN = baseStation.allowSetupOverWAN
        copy.baseStation.timeZoneIdentifier = baseStation.timeZoneIdentifier
        copy.baseStation.ntpServer = baseStation.ntpServer
        copy.baseStation.saveDiagnosticsAndUsage = baseStation.saveDiagnosticsAndUsage

        copy.internet.connectionMethod = InternetConnectionMethod(rawValue: internet.connectionMethod) ?? existing.internet.connectionMethod
        copy.internet.ipv4Address = internet.ipv4Address
        copy.internet.subnetMask = internet.subnetMask
        copy.internet.routerAddress = internet.routerAddress
        copy.internet.dnsServers = internet.dnsServers
        copy.internet.domainName = internet.domainName
        copy.internet.pppoeAccountName = internet.pppoeAccountName
        copy.internet.ipv6Mode = IPv6Mode(rawValue: internet.ipv6Mode) ?? existing.internet.ipv6Mode

        copy.wireless.networkMode = WirelessNetworkMode(rawValue: wireless.networkMode) ?? existing.wireless.networkMode
        copy.wireless.ssid = wireless.ssid
        copy.wireless.securityMode = WirelessSecurityMode(rawValue: wireless.securityMode) ?? existing.wireless.securityMode
        copy.wireless.passphrase = (wireless.passphrase?.isEmpty == false) ? SecretValue(wireless.passphrase!) : nil
        copy.wireless.separate5GHzNetworkName = wireless.separate5GHzNetworkName
        copy.wireless.guestNetworkEnabled = wireless.guestNetworkEnabled
        copy.wireless.guestNetworkSSID = wireless.guestNetworkSSID
        copy.wireless.countryCode = wireless.countryCode
        copy.wireless.hiddenNetwork = wireless.hiddenNetwork

        copy.network.routerMode = RouterMode(rawValue: network.routerMode) ?? existing.network.routerMode
        copy.network.dhcpRangeStart = network.dhcpRangeStart
        copy.network.dhcpRangeEnd = network.dhcpRangeEnd
        copy.network.dhcpLeaseMinutes = network.dhcpLeaseMinutes
        copy.network.natPMPEnabled = network.natPMPEnabled
        copy.network.igmpSnoopingEnabled = network.igmpSnoopingEnabled
        return copy
    }
}

private struct WebAdvancedDTO: Codable, Sendable {
    var snmpEnabled: Bool
    var snmpCommunity: String?
    var snmpAllowOverWAN: Bool
    var syslogEnabled: Bool
    var syslogServerHost: String
    var statusLEDMode: UInt32
    var transmitPowerPercent: Int
    var multicastRateMbps: Int
    var interferenceRobustness: Bool
    var ethernetSpeedDuplex: String

    init(from adv: AdvancedConfiguration) {
        self.snmpEnabled = adv.snmp.isEnabled
        self.snmpCommunity = nil
        self.snmpAllowOverWAN = adv.snmp.allowOverWAN
        self.syslogEnabled = adv.remoteSyslog.isEnabled
        self.syslogServerHost = adv.remoteSyslog.serverHost
        self.statusLEDMode = adv.statusLEDMode.rawValue
        self.transmitPowerPercent = adv.radioTuning.transmitPowerPercent
        self.multicastRateMbps = adv.radioTuning.multicastRateMbps
        self.interferenceRobustness = adv.radioTuning.interferenceRobustness
        self.ethernetSpeedDuplex = adv.ethernetPort.speedDuplex
    }

    func toModel(existing: AdvancedConfiguration) -> AdvancedConfiguration {
        var copy = existing
        copy.snmp.isEnabled = snmpEnabled
        copy.snmp.communityString = (snmpCommunity?.isEmpty == false) ? SecretValue(snmpCommunity!) : nil
        copy.snmp.allowOverWAN = snmpAllowOverWAN
        copy.remoteSyslog.isEnabled = syslogEnabled
        copy.remoteSyslog.serverHost = syslogServerHost
        copy.statusLEDMode = StatusLEDMode(rawValue: statusLEDMode) ?? existing.statusLEDMode
        copy.radioTuning.transmitPowerPercent = transmitPowerPercent
        copy.radioTuning.multicastRateMbps = multicastRateMbps
        copy.radioTuning.interferenceRobustness = interferenceRobustness
        copy.ethernetPort.speedDuplex = ethernetSpeedDuplex
        return copy
    }
}

private struct WebDeviceStateDTO: Encodable, Sendable {
    let station: AirPortBaseStation
    let isAuthenticated: Bool
    let snapshotVersion: String?
    let airPlay: WebAirPlayDTO?
    let core: WebCoreDTO?
    let advanced: WebAdvancedDTO?
    let rawProperties: [RawPropertyEntry]
}

/// Full-parity, testable HTTP router powering both the embedded macOS Web UI and standalone CLI server.
public actor WebRequestRouter {
    private let authManager: WebAuthManager
    private let safetyGuard: SafetyGuard
    private let errorLogStore: ErrorLogStore
    private let acpClient: ACPClient
    private let inspectionService: InspectionService
    private let airPlayService: AirPlayService
    private let configService: ConfigurationService
    private let advancedService: AdvancedConfigurationService
    private let firmwareService: FirmwareService
    private let backupService: BackupService

    private var devices: [AirPortBaseStation]
    private var snapshotVersions: [String: String] = [:]
    private var sessions: [String: ACPSession] = [:]
    private var snapshots: [String: DeviceConfigurationSnapshot] = [:]
    private var pendingDrafts: [String: PendingWebDraft] = [:]
    private var pendingFirmware: [String: (FirmwarePackage, FirmwareVerificationResult)] = [:]

    public init(
        authManager: WebAuthManager,
        safetyGuard: SafetyGuard,
        errorLogStore: ErrorLogStore,
        initialDevices: [AirPortBaseStation] = []
    ) {
        self.authManager = authManager
        self.safetyGuard = safetyGuard
        self.errorLogStore = errorLogStore
        let client = TCPACPClient(safetyGuard: safetyGuard, errorLogStore: errorLogStore)
        self.acpClient = client
        self.inspectionService = DefaultInspectionService(acpClient: client)
        self.airPlayService = DefaultAirPlayService(acpClient: client, safetyGuard: safetyGuard)
        self.configService = DefaultConfigurationService(acpClient: client, safetyGuard: safetyGuard)
        self.advancedService = DefaultAdvancedConfigurationService(acpClient: client, safetyGuard: safetyGuard)
        self.firmwareService = DefaultFirmwareService(safetyGuard: safetyGuard)
        self.backupService = DefaultBackupService()
        self.devices = initialDevices
    }

    public func setSnapshotVersion(_ version: String, forDevice deviceId: String) {
        snapshotVersions[deviceId] = version
    }

    public func updateDevices(_ newDevices: [AirPortBaseStation]) {
        self.devices = AirPortBaseStation.mergeDiscovered(
            newDevices,
            existing: self.devices,
            activeDeviceId: sessions.keys.first,
            activeMAC: sessions.values.first?.macAddress,
            activeHost: sessions.values.first?.host
        )
    }

    public func handle(_ request: WebHTTPRequest) async -> WebHTTPResponse {
        let components = request.path.split(separator: "?", maxSplits: 1)
        let cleanPath = components.first.map(String.init) ?? request.path
        let queryString = components.count > 1 ? String(components[1]) : ""

        // Public PWA static assets so iOS/Android/desktop browsers can install Tarmac as a Home Screen app.
        if request.method == "GET" {
            switch cleanPath {
            case "/", "/index.html":
                return WebHTTPResponse(
                    statusCode: 200,
                    headers: ["Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store"],
                    body: Data(WebUIResources.indexHTML.utf8)
                )
            case "/manifest.webmanifest":
                return WebHTTPResponse(
                    statusCode: 200,
                    headers: ["Content-Type": "application/manifest+json; charset=utf-8"],
                    body: Data(WebUIResources.manifestJSON.utf8)
                )
            case "/sw.js":
                return WebHTTPResponse(
                    statusCode: 200,
                    headers: ["Content-Type": "application/javascript; charset=utf-8", "Cache-Control": "no-cache"],
                    body: Data(WebUIResources.serviceWorkerJS.utf8)
                )
            case "/icon.png", "/apple-touch-icon.png":
                if let png = WebUIResources.appIconPNGData() {
                    return WebHTTPResponse(
                        statusCode: 200,
                        headers: ["Content-Type": "image/png", "Cache-Control": "public, max-age=86400"],
                        body: png
                    )
                }
                return WebHTTPResponse(
                    statusCode: 200,
                    headers: ["Content-Type": "image/svg+xml; charset=utf-8", "Cache-Control": "public, max-age=86400"],
                    body: Data(WebUIResources.iconSVG.utf8)
                )
            case "/icon.svg":
                return WebHTTPResponse(
                    statusCode: 200,
                    headers: ["Content-Type": "image/svg+xml; charset=utf-8", "Cache-Control": "public, max-age=86400"],
                    body: Data(WebUIResources.iconSVG.utf8)
                )
            default:
                break
            }
        }

        // Unauthenticated login endpoint
        if request.method == "POST" && cleanPath == "/api/auth/login" {
            return await handleLogin(request)
        }

        // Everything else under /api/ requires a valid session
        guard let session = await authManager.validate(sessionId: request.sessionCookie) else {
            return .jsonError(
                statusCode: 401,
                error: UserFacingError(
                    code: "UNAUTHORIZED",
                    userTitle: "Sign-In Required",
                    userMessage: "Please sign in with your Web UI password to continue.",
                    nextStep: "Enter the access password and sign in."
                )
            )
        }

        if request.method == "POST" && cleanPath == "/api/auth/logout" {
            let clearedCookie = await authManager.logout(sessionId: session.sessionId)
            return .jsonOK(["status": "signed_out"], extraHeaders: ["Set-Cookie": clearedCookie])
        }

        if request.method == "GET" && cleanPath == "/api/auth/session" {
            struct SessionResponse: Encodable {
                let authenticated: Bool
                let expiresAt: String
            }
            return .jsonOK(SessionResponse(authenticated: true, expiresAt: ISO8601DateFormatter().string(from: session.expiresAt)))
        }

        if request.method == "GET" && cleanPath == "/api/devices" {
            return .jsonOK(devices)
        }

        if request.method == "GET" && cleanPath == "/api/topology" {
            struct TopologyResponse: Encodable {
                let rootNode: NetworkTopologyNode
                let deviceNodes: [NetworkTopologyNode]
                let links: [NetworkTopologyLink]
                let authenticatedDeviceIDs: [String]
            }
            let graph = NetworkTopologyGraph.build(from: devices)
            return .jsonOK(TopologyResponse(
                rootNode: graph.rootNode,
                deviceNodes: graph.deviceNodes,
                links: graph.links,
                authenticatedDeviceIDs: Array(sessions.keys)
            ))
        }

        if request.method == "POST" && cleanPath == "/api/devices/connect" {
            return await handleDeviceConnect(request)
        }

        if request.method == "GET" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/state") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/state")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return handleGetDeviceState(deviceId: deviceId)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/stage-raw") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/stage-raw")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleStageRaw(request, deviceId: deviceId)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/firmware/verify-catalog") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/firmware/verify-catalog")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleVerifyCatalogFirmware(request, deviceId: deviceId)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/firmware/verify-upload") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/firmware/verify-upload")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleVerifyUploadedFirmware(request, deviceId: deviceId)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/firmware/flash") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/firmware/flash")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleFlashFirmware(request, deviceId: deviceId)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/stage") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/stage")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleStage(request, deviceId: deviceId)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/apply") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/apply")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleApply(request, deviceId: deviceId)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/preview-changes") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/preview-changes")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            let token = await safetyGuard.mintToken(forDevice: deviceId, action: .applyConfiguration)
            return .jsonOK([
                "deviceId": deviceId,
                "baseSnapshotVersion": snapshotVersions[deviceId] ?? "v1",
                "confirmationToken": token
            ])
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/restart") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/restart")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleMaintenanceAction(deviceId: deviceId, action: .restart)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/restore-defaults") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/restore-defaults")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            return await handleMaintenanceAction(deviceId: deviceId, action: .restoreDefaults)
        }

        if request.method == "GET" && cleanPath == "/api/firmware/catalog" {
            let model = queryParam("model", in: queryString) ?? "AirPort10,115"
            struct CatalogItem: Encodable {
                let model: String
                let version: String
                let sizeBytes: Int64
                let isNewest: Bool
            }
            let catalog = (try? await firmwareService.fetchCatalog(for: model)) ?? []
            return .jsonOK(catalog.map {
                CatalogItem(model: $0.targetModelIdentifier, version: $0.version, sizeBytes: $0.sizeBytes, isNewest: $0.isNewest)
            })
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/backup/export") {
            let rawID = extractDeviceId(from: cleanPath, suffix: "/backup/export")
            let deviceId = rawID.removingPercentEncoding ?? rawID
            struct ExportBody: Decodable { let format: String? }
            let body = try? JSONDecoder().decode(ExportBody.self, from: request.body)
            let format: BackupFormat = (body?.format == "baseconfig") ? .baseconfig : .apxconfig
            let station = devices.first { $0.id == deviceId }
            let snap = snapshots[deviceId] ?? DeviceConfigurationSnapshot(deviceId: deviceId, snapshotVersion: "v1", properties: [:])
            if let backup = try? backupService.exportBackup(
                snapshot: snap,
                modelIdentifier: station?.modelIdentifier ?? "AirPort10,115",
                firmwareVersion: station?.firmwareVersion ?? "7.8.1",
                format: format,
                sections: Set(BackupSection.allCases)
            ) {
                let ext = format == .baseconfig ? "baseconfig" : "apxconfig"
                let safeName = (station?.name ?? "airport").replacingOccurrences(of: " ", with: "-")
                return WebHTTPResponse(
                    statusCode: 200,
                    headers: [
                        "Content-Type": format == .baseconfig ? "application/xml" : "application/json",
                        "Content-Disposition": "attachment; filename=\"\(safeName).\(ext)\""
                    ],
                    body: backup.payload
                )
            }
        }

        return .jsonError(
            statusCode: 404,
            error: UserFacingError(
                code: "NOT_FOUND",
                userTitle: "Endpoint Not Found",
                userMessage: "The requested resource is not available.",
                nextStep: "Refresh the page and try again."
            )
        )
    }

    private func handleLogin(_ request: WebHTTPRequest) async -> WebHTTPResponse {
        struct LoginBody: Decodable { let password: String }
        guard let body = try? JSONDecoder().decode(LoginBody.self, from: request.body) else {
            return .jsonError(statusCode: 400, error: .invalidInput(field: "Password", reason: "Provide a password to sign in."))
        }
        do {
            let result = try await authManager.login(password: body.password, clientIP: request.clientIP)
            return .jsonOK(["authenticated": true], extraHeaders: ["Set-Cookie": result.setCookieHeader])
        } catch WebAuthError.rateLimited(let retryAfter) {
            return WebHTTPResponse(
                statusCode: 429,
                headers: ["Content-Type": "application/json", "Retry-After": String(retryAfter)],
                body: WebHTTPResponse.jsonError(
                    statusCode: 429,
                    error: UserFacingError(
                        code: "RATE_LIMITED",
                        userTitle: "Too Many Attempts",
                        userMessage: "Too many failed sign-in attempts. Access is temporarily paused.",
                        nextStep: "Wait \(retryAfter) seconds before trying again."
                    )
                ).body
            )
        } catch {
            let err = UserFacingError.invalidPassword()
            await errorLogStore.recordError(
                operation: "web.auth.login",
                deviceIdentifier: request.clientIP,
                error: err,
                diagnosticDetail: "Failed Web UI sign-in from \(request.clientIP)"
            )
            return .jsonError(statusCode: 401, error: err)
        }
    }

    private func handleDeviceConnect(_ request: WebHTTPRequest) async -> WebHTTPResponse {
        struct ConnectBody: Decodable {
            let host: String
            let password: String
            let deviceId: String?
        }
        guard let body = try? JSONDecoder().decode(ConnectBody.self, from: request.body) else {
            return .jsonError(statusCode: 400, error: .invalidInput(field: "Connection", reason: "Enter an IP address and password."))
        }
        let host = body.host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else {
            return .jsonError(statusCode: 400, error: .invalidInput(field: "IP Address", reason: "Enter a valid IP address or hostname."))
        }

        let existing = devices.first { $0.id == body.deviceId || $0.ipAddress == host }
        do {
            let session = try await acpClient.connect(
                host: host,
                port: ACPPacket.defaultPort,
                deviceId: existing?.id ?? body.deviceId ?? host,
                modelIdentifier: existing?.modelIdentifier ?? "AirPort10,115",
                firmwareVersion: existing?.firmwareVersion ?? "7.8.1",
                password: SecretValue(body.password)
            )
            let props = try await acpClient.readProperties(session: session)
            let refreshed = try await inspectionService.fetchSummary(session: session)

            var finalID = refreshed.id
            if let idx = devices.firstIndex(where: {
                $0.id == refreshed.id ||
                ($0.macAddress != nil && $0.macAddress == refreshed.macAddress) ||
                $0.ipAddress == host ||
                ($0.hostname != nil && $0.hostname == host)
            }) {
                let existing = devices[idx]
                let merged = AirPortBaseStation(
                    id: existing.id,
                    name: refreshed.name,
                    modelIdentifier: refreshed.modelIdentifier,
                    ipAddress: host,
                    hostname: existing.hostname ?? refreshed.hostname,
                    macAddress: refreshed.macAddress ?? existing.macAddress,
                    firmwareVersion: refreshed.firmwareVersion,
                    airPlaySpeakerName: refreshed.airPlaySpeakerName ?? existing.airPlaySpeakerName,
                    connectionPath: refreshed.connectionPath,
                    warnings: refreshed.warnings,
                    isHomeKitManaged: refreshed.isHomeKitManaged
                )
                devices[idx] = merged
                finalID = merged.id
            } else {
                devices.append(refreshed)
            }

            let updatedSession = ACPSession(
                deviceId: finalID,
                host: session.host,
                port: session.port,
                modelIdentifier: session.modelIdentifier,
                firmwareVersion: session.firmwareVersion,
                macAddress: session.macAddress,
                headerKey: session.headerKey,
                password: session.password,
                openedAt: session.openedAt
            )
            sessions[finalID] = updatedSession

            let version = UUID().uuidString
            snapshotVersions[finalID] = version
            snapshots[finalID] = DeviceConfigurationSnapshot(
                deviceId: finalID,
                snapshotVersion: version,
                properties: props,
                connectionPathIsWireless: refreshed.connectionPath == .wifiClient || refreshed.connectionPath == .wifiExtend
            )

            return handleGetDeviceState(deviceId: finalID)
        } catch let err as UserFacingError {
            await errorLogStore.recordError(operation: "web.device.connect", deviceIdentifier: host, error: err, diagnosticDetail: err.code)
            return .jsonError(statusCode: 400, error: err)
        } catch {
            let friendly = UserFacingError.deviceUnreachable(host: host)
            await errorLogStore.recordError(operation: "web.device.connect", deviceIdentifier: host, error: friendly, diagnosticDetail: String(describing: error))
            return .jsonError(statusCode: 502, error: friendly)
        }
    }

    private func handleGetDeviceState(deviceId: String) -> WebHTTPResponse {
        guard let station = devices.first(where: { $0.id == deviceId || $0.ipAddress == deviceId }) else {
            return .jsonError(statusCode: 404, error: .deviceUnreachable(host: deviceId))
        }
        let isAuthed = sessions[station.id] != nil
        if let snap = snapshots[station.id], isAuthed {
            let airPlay = DefaultAirPlayService.decodeAirPlayConfig(from: snap.properties)
            let core = DefaultConfigurationService.decodeCoreConfig(from: snap.properties)
            let adv = DefaultAdvancedConfigurationService.decodeAdvancedConfig(from: snap.properties)
            return .jsonOK(WebDeviceStateDTO(
                station: station,
                isAuthenticated: true,
                snapshotVersion: snap.snapshotVersion,
                airPlay: WebAirPlayDTO(from: airPlay),
                core: WebCoreDTO(from: core),
                advanced: WebAdvancedDTO(from: adv),
                rawProperties: adv.rawProperties
            ))
        }
        return .jsonOK(WebDeviceStateDTO(
            station: station,
            isAuthenticated: false,
            snapshotVersion: nil,
            airPlay: nil,
            core: nil,
            advanced: nil,
            rawProperties: []
        ))
    }

    private func handleStage(_ request: WebHTTPRequest, deviceId: String) async -> WebHTTPResponse {
        guard let snap = snapshots[deviceId], sessions[deviceId] != nil else {
            return .jsonError(statusCode: 401, error: .invalidInput(field: "Session", reason: "Sign in to this base station before reviewing changes."))
        }
        struct StageRequest: Decodable {
            let section: String
            let airPlay: WebAirPlayDTO?
            let core: WebCoreDTO?
            let advanced: WebAdvancedDTO?
        }
        guard let body = try? JSONDecoder().decode(StageRequest.self, from: request.body) else {
            return .jsonError(statusCode: 400, error: .invalidInput(field: "Changes", reason: "Invalid configuration payload."))
        }

        do {
            let changeSet: PendingChangeSet
            switch body.section {
            case "airPlay":
                guard let dto = body.airPlay else {
                    return .jsonError(statusCode: 400, error: .invalidInput(field: "AirPlay", reason: "Missing AirPlay settings."))
                }
                let model = dto.toModel()
                try model.validate()
                changeSet = try await airPlayService.stageAirPlayUpdate(current: snap, proposed: model)
                if !changeSet.diffs.isEmpty {
                    pendingDrafts[changeSet.confirmationToken] = .airPlay(model, changeSet)
                }
            case "core":
                guard let dto = body.core else {
                    return .jsonError(statusCode: 400, error: .invalidInput(field: "Configuration", reason: "Missing configuration settings."))
                }
                let existing = DefaultConfigurationService.decodeCoreConfig(from: snap.properties)
                let model = dto.toModel(existing: existing)
                try model.validate()
                changeSet = try await configService.stageCoreUpdate(current: snap, proposed: model)
                if !changeSet.diffs.isEmpty {
                    pendingDrafts[changeSet.confirmationToken] = .core(model, changeSet)
                }
            case "advanced":
                guard let dto = body.advanced else {
                    return .jsonError(statusCode: 400, error: .invalidInput(field: "Advanced", reason: "Missing advanced settings."))
                }
                let existing = DefaultAdvancedConfigurationService.decodeAdvancedConfig(from: snap.properties)
                let model = dto.toModel(existing: existing)
                changeSet = try await advancedService.stageAdvancedUpdate(current: snap, proposed: model)
                if !changeSet.diffs.isEmpty {
                    pendingDrafts[changeSet.confirmationToken] = .advanced(model, changeSet)
                }
            default:
                return .jsonError(statusCode: 400, error: .invalidInput(field: "Section", reason: "Unknown configuration section."))
            }
            return .jsonOK(changeSet)
        } catch let err as UserFacingError {
            return .jsonError(statusCode: 400, error: err)
        } catch {
            return .jsonError(statusCode: 400, error: .unexpected(operation: "preparing configuration changes"))
        }
    }

    private func handleApply(_ request: WebHTTPRequest, deviceId: String) async -> WebHTTPResponse {
        struct ApplyBody: Decodable {
            let confirmationToken: String
            let baseSnapshotVersion: String
        }
        guard let body = try? JSONDecoder().decode(ApplyBody.self, from: request.body) else {
            return .jsonError(statusCode: 400, error: .invalidConfirmationToken())
        }
        if let currentVersion = snapshotVersions[deviceId] {
            do {
                try safetyGuard.assertNoConcurrentModification(
                    expectedSnapshotVersion: body.baseSnapshotVersion,
                    currentSnapshotVersion: currentVersion
                )
            } catch let conflict as UserFacingError {
                return .jsonError(statusCode: 409, error: conflict)
            } catch {
                return .jsonError(statusCode: 409, error: .concurrentEditConflict())
            }
        }

        if let draft = pendingDrafts.removeValue(forKey: body.confirmationToken),
           let session = sessions[deviceId] {
            do {
                switch draft {
                case .airPlay(let model, let changeSet):
                    _ = try await airPlayService.applyAirPlayUpdate(
                        session: session,
                        changeSet: changeSet,
                        proposed: model,
                        confirmationToken: body.confirmationToken
                    )
                case .core(let model, let changeSet):
                    _ = try await configService.applyCoreUpdate(
                        session: session,
                        changeSet: changeSet,
                        proposed: model,
                        confirmationToken: body.confirmationToken
                    )
                case .advanced(let model, let changeSet):
                    _ = try await advancedService.applyAdvancedUpdate(
                        session: session,
                        changeSet: changeSet,
                        proposed: model,
                        confirmationToken: body.confirmationToken
                    )
                case .rawEdit(let key, let value, _):
                    try await acpClient.writeProperties(
                        session: session,
                        updates: [key: value],
                        confirmationToken: body.confirmationToken
                    )
                }

                // Refresh device snapshot after apply with brief retry for reload.
                var refreshedProps: [String: ACPPropertyValue]?
                for attempt in 0..<3 {
                    if attempt > 0 { try? await Task.sleep(nanoseconds: 1_500_000_000) }
                    if let props = try? await acpClient.readProperties(session: session) {
                        refreshedProps = props
                        break
                    }
                }
                if let props = refreshedProps {
                    let newVersion = UUID().uuidString
                    snapshotVersions[deviceId] = newVersion
                    snapshots[deviceId] = DeviceConfigurationSnapshot(
                        deviceId: deviceId,
                        snapshotVersion: newVersion,
                        properties: props,
                        connectionPathIsWireless: snapshots[deviceId]?.connectionPathIsWireless ?? false
                    )
                }
                return handleGetDeviceState(deviceId: deviceId)
            } catch let err as UserFacingError {
                return .jsonError(statusCode: 400, error: err)
            } catch {
                return .jsonError(statusCode: 500, error: .unexpected(operation: "applying configuration changes"))
            }
        }

        do {
            try await safetyGuard.validateAndConsume(token: body.confirmationToken, forDevice: deviceId, action: .applyConfiguration)
            snapshotVersions[deviceId] = UUID().uuidString
            return .jsonOK(["status": "applied", "deviceId": deviceId])
        } catch let err as UserFacingError {
            return .jsonError(statusCode: 400, error: err)
        } catch {
            return .jsonError(statusCode: 400, error: .invalidConfirmationToken())
        }
    }

    private func handleStageRaw(_ request: WebHTTPRequest, deviceId: String) async -> WebHTTPResponse {
        guard let snap = snapshots[deviceId], sessions[deviceId] != nil else {
            return .jsonError(statusCode: 401, error: .invalidInput(field: "Session", reason: "Sign in to this base station before editing raw properties."))
        }
        struct RawEditBody: Decodable {
            let key: String
            let value: String
        }
        guard let body = try? JSONDecoder().decode(RawEditBody.self, from: request.body) else {
            return .jsonError(statusCode: 400, error: .invalidInput(field: "Raw Property", reason: "Provide a 4-character key and value."))
        }
        let key = body.key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard key.count == 4 else {
            return .jsonError(statusCode: 400, error: .invalidInput(field: "Property Key", reason: "ACP property keys must be exactly 4 characters."))
        }
        do {
            let propValue = ACPPropertyValue.string(body.value)
            let changeSet = try await advancedService.stageRawPropertyEdit(current: snap, key: key, value: propValue)
            pendingDrafts[changeSet.confirmationToken] = .rawEdit(key, propValue, changeSet)
            return .jsonOK(changeSet)
        } catch let err as UserFacingError {
            return .jsonError(statusCode: 400, error: err)
        } catch {
            return .jsonError(statusCode: 400, error: .unexpected(operation: "staging raw property edit"))
        }
    }

    private func handleVerifyCatalogFirmware(_ request: WebHTTPRequest, deviceId: String) async -> WebHTTPResponse {
        guard let station = devices.first(where: { $0.id == deviceId || $0.ipAddress == deviceId }) else {
            return .jsonError(statusCode: 404, error: .deviceUnreachable(host: deviceId))
        }
        struct VerifyCatalogBody: Decodable {
            let model: String?
            let version: String
        }
        guard let body = try? JSONDecoder().decode(VerifyCatalogBody.self, from: request.body) else {
            return .jsonError(statusCode: 400, error: .firmwareVerificationFailed(reason: "Specify a firmware version to verify."))
        }
        let targetModel = body.model ?? station.modelIdentifier
        do {
            let catalog = try await firmwareService.fetchCatalog(for: targetModel)
            guard let entry = catalog.first(where: { $0.version == body.version }) else {
                return .jsonError(statusCode: 404, error: .firmwareVerificationFailed(reason: "Firmware version \(body.version) was not found in Apple's catalog."))
            }
            let downloaded = try await firmwareService.download(package: entry)
            let result = try await firmwareService.verify(package: downloaded, for: station)
            if let token = result.confirmationToken, result.isModelCompatible && result.isIntegrityVerified {
                pendingFirmware[token] = (downloaded, result)
            }
            struct VerifyResponse: Encodable {
                let version: String
                let isModelCompatible: Bool
                let isIntegrityVerified: Bool
                let sha256Digest: String
                let verificationSummary: String
                let confirmationToken: String?
            }
            return .jsonOK(VerifyResponse(
                version: downloaded.version,
                isModelCompatible: result.isModelCompatible,
                isIntegrityVerified: result.isIntegrityVerified,
                sha256Digest: result.sha256Digest,
                verificationSummary: result.verificationSummary,
                confirmationToken: result.confirmationToken
            ))
        } catch let err as UserFacingError {
            return .jsonError(statusCode: 400, error: err)
        } catch {
            return .jsonError(statusCode: 500, error: .firmwareVerificationFailed(reason: "Unable to download and verify firmware \(body.version)."))
        }
    }

    private func handleVerifyUploadedFirmware(_ request: WebHTTPRequest, deviceId: String) async -> WebHTTPResponse {
        guard let station = devices.first(where: { $0.id == deviceId || $0.ipAddress == deviceId }) else {
            return .jsonError(statusCode: 404, error: .deviceUnreachable(host: deviceId))
        }
        let filename = request.headers["X-Filename"] ?? request.headers["x-filename"] ?? "uploaded.basebinary"
        let versionName = URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent
        let digest = ACPCrypto.sha256Hex(request.body)
        let package = FirmwarePackage(
            source: .localFile(URL(fileURLWithPath: filename)),
            targetModelIdentifier: station.modelIdentifier,
            version: versionName,
            sha256Digest: digest,
            sizeBytes: Int64(request.body.count),
            rawData: request.body
        )
        do {
            let result = try await firmwareService.verify(package: package, for: station)
            if let token = result.confirmationToken, result.isModelCompatible && result.isIntegrityVerified {
                pendingFirmware[token] = (package, result)
            }
            struct VerifyResponse: Encodable {
                let version: String
                let isModelCompatible: Bool
                let isIntegrityVerified: Bool
                let sha256Digest: String
                let verificationSummary: String
                let confirmationToken: String?
            }
            return .jsonOK(VerifyResponse(
                version: versionName,
                isModelCompatible: result.isModelCompatible,
                isIntegrityVerified: result.isIntegrityVerified,
                sha256Digest: result.sha256Digest,
                verificationSummary: result.verificationSummary,
                confirmationToken: result.confirmationToken
            ))
        } catch let err as UserFacingError {
            return .jsonError(statusCode: 400, error: err)
        } catch {
            return .jsonError(statusCode: 400, error: .firmwareVerificationFailed(reason: "Unable to verify the uploaded firmware file."))
        }
    }

    private func handleFlashFirmware(_ request: WebHTTPRequest, deviceId: String) async -> WebHTTPResponse {
        guard let session = sessions[deviceId] else {
            return .jsonError(statusCode: 401, error: .invalidInput(field: "Session", reason: "Sign in to this base station before installing firmware."))
        }
        struct FlashBody: Decodable {
            let confirmationToken: String
        }
        guard let body = try? JSONDecoder().decode(FlashBody.self, from: request.body),
              let (package, verification) = pendingFirmware.removeValue(forKey: body.confirmationToken) else {
            return .jsonError(statusCode: 400, error: .invalidConfirmationToken())
        }
        do {
            try await firmwareService.flash(
                session: session,
                package: package,
                verification: verification,
                confirmationToken: body.confirmationToken,
                progress: { _ in }
            )
            return .jsonOK(["status": "staged", "version": package.version])
        } catch let err as UserFacingError {
            return .jsonError(statusCode: 400, error: err)
        } catch {
            return .jsonError(statusCode: 500, error: .unexpected(operation: "installing verified firmware"))
        }
    }

    private func handleMaintenanceAction(deviceId: String, action: SafetyAction) async -> WebHTTPResponse {
        guard let session = sessions[deviceId] else {
            return .jsonError(statusCode: 401, error: .invalidInput(field: "Session", reason: "Sign in to this base station first."))
        }
        do {
            let token = await safetyGuard.mintToken(forDevice: deviceId, action: action)
            if action == .restart {
                try await acpClient.restart(session: session, confirmationToken: token)
                return .jsonOK(["status": "restarting"])
            } else {
                try await acpClient.restoreDefaults(session: session, confirmationToken: token)
                return .jsonOK(["status": "resetting"])
            }
        } catch let err as UserFacingError {
            return .jsonError(statusCode: 400, error: err)
        } catch {
            return .jsonError(statusCode: 500, error: .unexpected(operation: "sending command to base station"))
        }
    }

    private func extractDeviceId(from path: String, suffix: String) -> String {
        let prefix = "/api/devices/"
        let stripped = path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
        return stripped.hasSuffix(suffix) ? String(stripped.dropLast(suffix.count)) : stripped
    }

    private func queryParam(_ name: String, in query: String) -> String? {
        for pair in query.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1)
            if kv.count == 2 && kv[0] == name {
                return String(kv[1]).removingPercentEncoding ?? String(kv[1])
            }
        }
        return nil
    }
}
