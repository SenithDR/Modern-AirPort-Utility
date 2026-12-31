import Foundation
import AirPortCore

/// Coordinator for the cross-platform password-protected HTTPS Web UI server.
public final class AirPortWebServer: Sendable {
    public let bindHost: String
    public let port: UInt16
    public let tlsConfiguration: TLSConfiguration
    public let router: WebRequestRouter
    private let logScheduler: LogCleanupScheduler

    public init(
        bindHost: String = "127.0.0.1",
        port: UInt16 = 8443,
        adminPassword: SecretValue,
        allowHTTP: Bool = false,
        certificatePath: String? = nil,
        privateKeyPath: String? = nil,
        initialDevices: [AirPortBaseStation] = []
    ) {
        self.bindHost = bindHost
        self.port = port
        let tls = TLSConfigurationProvider.resolve(
            bindHost: bindHost,
            allowHTTP: allowHTTP,
            certificatePath: certificatePath,
            privateKeyPath: privateKeyPath
        )
        self.tlsConfiguration = tls
        let logStore = FileErrorLogStore()
        let safetyGuard = DefaultSafetyGuard()
        let auth = WebAuthManager(adminPassword: adminPassword, isHTTPS: tls.requireHTTPS)
        self.router = WebRequestRouter(
            authManager: auth,
            safetyGuard: safetyGuard,
            errorLogStore: logStore,
            initialDevices: initialDevices
        )
        self.logScheduler = LogCleanupScheduler(logStore: logStore, intervalSeconds: 3600)
    }

    public func startDiagnosticsBanner() async -> String {
        await logScheduler.start()
        let scheme = tlsConfiguration.requireHTTPS ? "https" : "http"
        var lines = [
            "AirPortExpress Web Server ready at \(scheme)://\(bindHost):\(port)"
        ]
        if let warning = tlsConfiguration.warningMessage {
            lines.append("WARNING: \(warning)")
        }
        return lines.joined(separator: "\n")
    }
}
