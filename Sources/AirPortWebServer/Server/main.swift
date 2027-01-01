import Foundation
import AirPortCore
import AirPortWebCore

@main
struct AirPortWebServerMain {
    static func main() async {
        let args = CommandLine.arguments
        let allowHTTP = args.contains("--allow-http")
        let bindHost = allowHTTP ? "127.0.0.1" : "0.0.0.0"
        let port: UInt16 = 3232
        let password = ProcessInfo.processInfo.environment["AIRPORT_WEB_PASSWORD"] ?? "change-me-local"
        let server = AirPortWebServer(
            bindHost: bindHost,
            port: port,
            adminPassword: SecretValue(password),
            allowHTTP: allowHTTP
        )
        let banner = await server.startDiagnosticsBanner()
        print(banner)
    }
}
