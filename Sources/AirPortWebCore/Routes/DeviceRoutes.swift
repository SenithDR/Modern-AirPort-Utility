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
                let userMessage: String
                let nextStep: String
            }
            let error: Inner
        }
        let payload = (try? JSONEncoder().encode(
            Envelope(error: .init(code: error.code, userMessage: error.userMessage, nextStep: error.nextStep))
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

/// Pure, testable HTTP router matching `specs/001-airport-express-utility/contracts/web-ui-api.md`.
public actor WebRequestRouter {
    private let authManager: WebAuthManager
    private let safetyGuard: SafetyGuard
    private let errorLogStore: ErrorLogStore
    private let firmwareService: FirmwareService
    private let backupService: BackupService
    private var devices: [AirPortBaseStation]
    private var snapshotVersions: [String: String] = [:]

    public init(
        authManager: WebAuthManager,
        safetyGuard: SafetyGuard,
        errorLogStore: ErrorLogStore,
        initialDevices: [AirPortBaseStation] = []
    ) {
        self.authManager = authManager
        self.safetyGuard = safetyGuard
        self.errorLogStore = errorLogStore
        self.firmwareService = DefaultFirmwareService(safetyGuard: safetyGuard)
        self.backupService = DefaultBackupService()
        self.devices = initialDevices
    }

    public func setSnapshotVersion(_ version: String, forDevice deviceId: String) {
        snapshotVersions[deviceId] = version
    }

    public func updateDevices(_ newDevices: [AirPortBaseStation]) {
        self.devices = newDevices
    }

    public func handle(_ request: WebHTTPRequest) async -> WebHTTPResponse {
        let cleanPath = request.path.split(separator: "?", maxSplits: 1).first.map(String.init) ?? request.path

        // Static UI landing page
        if request.method == "GET" && (cleanPath == "/" || cleanPath == "/index.html") {
            return WebHTTPResponse(
                statusCode: 200,
                headers: ["Content-Type": "text/html; charset=utf-8"],
                body: Data(WebUIResources.indexHTML.utf8)
            )
        }

        // Unauthenticated auth endpoint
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

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/apply") {
            return await handleApply(request, path: cleanPath)
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/preview-changes") {
            let deviceId = extractDeviceId(from: cleanPath, suffix: "/preview-changes")
            let token = await safetyGuard.mintToken(forDevice: deviceId, action: .applyConfiguration)
            return .jsonOK([
                "deviceId": deviceId,
                "baseSnapshotVersion": snapshotVersions[deviceId] ?? "v1",
                "confirmationToken": token
            ])
        }

        if request.method == "GET" && cleanPath == "/api/firmware/catalog" {
            let catalog = (try? await firmwareService.fetchCatalog(for: "AirPort10,115")) ?? []
            return .jsonOK(catalog.map { ["model": $0.targetModelIdentifier, "version": $0.version] })
        }

        if request.method == "POST" && cleanPath.hasPrefix("/api/devices/") && cleanPath.hasSuffix("/backup/export") {
            let deviceId = extractDeviceId(from: cleanPath, suffix: "/backup/export")
            let snap = DeviceConfigurationSnapshot(deviceId: deviceId, snapshotVersion: "v1", properties: [:])
            if let backup = try? backupService.exportBackup(
                snapshot: snap,
                modelIdentifier: "AirPort10,115",
                firmwareVersion: "7.8.1",
                format: .apxconfig,
                sections: Set(BackupSection.allCases)
            ) {
                return WebHTTPResponse(statusCode: 200, headers: ["Content-Type": "application/json"], body: backup.payload)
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

    private func handleApply(_ request: WebHTTPRequest, path: String) async -> WebHTTPResponse {
        struct ApplyBody: Decodable {
            let confirmationToken: String
            let baseSnapshotVersion: String
        }
        let deviceId = extractDeviceId(from: path, suffix: "/apply")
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

    private func extractDeviceId(from path: String, suffix: String) -> String {
        let prefix = "/api/devices/"
        let stripped = path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
        return stripped.hasSuffix(suffix) ? String(stripped.dropLast(suffix.count)) : stripped
    }
}
