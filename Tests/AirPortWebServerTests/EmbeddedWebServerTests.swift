import Foundation
import Network
import Testing
@testable import AirPortCore
@testable import AirPortWebCore

@Suite("Embedded Web Server Tests")
struct EmbeddedWebServerTests {
    @Test("Parses HTTP/1.1 request and serializes response with Content-Length")
    func httpRoundTrip() {
        let raw = Data("POST /api/auth/login HTTP/1.1\r\nHost: localhost:3232\r\nContent-Type: application/json\r\nCookie: apx_session=abc123\r\n\r\n{\"password\":\"test\"}".utf8)
        let req = EmbeddedHTTPSServer.parseHTTPRequest(raw, clientIP: "192.0.2.10")
        #expect(req?.method == "POST")
        #expect(req?.path == "/api/auth/login")
        #expect(req?.sessionCookie == "abc123")
        #expect(req?.clientIP == "192.0.2.10")
        #expect(String(data: req?.body ?? Data(), encoding: .utf8) == "{\"password\":\"test\"}")

        let response = WebHTTPResponse(statusCode: 200, headers: ["Content-Type": "application/json"], body: Data("{\"ok\":true}".utf8))
        let serialized = String(data: EmbeddedHTTPSServer.serializeHTTPResponse(response), encoding: .utf8) ?? ""
        #expect(serialized.hasPrefix("HTTP/1.1 200 OK\r\n"))
        #expect(serialized.contains("Content-Length: 11"))
        #expect(serialized.contains("Connection: close"))
        #expect(serialized.hasSuffix("{\"ok\":true}"))
    }

    @Test("Validates port range and defaults to 3232")
    func portValidation() throws {
        #expect(EmbeddedHTTPSServer.defaultPort == 3232)
        try EmbeddedHTTPSServer.validatePort(3232)
        try EmbeddedHTTPSServer.validatePort(1024)
        try EmbeddedHTTPSServer.validatePort(65535)

        for badPort: UInt16 in [0, 80, 443, 1023] {
            do {
                try EmbeddedHTTPSServer.validatePort(badPort)
                Issue.record("Expected invalid port error for \(badPort)")
            } catch let err as UserFacingError {
                #expect(err.code == "INVALID_INPUT")
            }
        }
    }

    @Test("Refuses to start without a Web UI password")
    func requiresPassword() async {
        let server = EmbeddedHTTPSServer()
        do {
            _ = try await server.start(
                bindHost: "127.0.0.1",
                port: 3232,
                adminPassword: SecretValue(""),
                tlsProfile: .automatic,
                pkcs12Passphrase: nil,
                devices: []
            )
            Issue.record("Expected WEBUI_PASSWORD_REQUIRED")
        } catch let err as UserFacingError {
            #expect(err.code == "WEBUI_PASSWORD_REQUIRED")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Serves PWA manifest, service worker, icon, and authenticated topology route")
    func servesPWAAssetsAndTopology() async {
        let auth = WebAuthManager(adminPassword: SecretValue("pwa-pass"), isHTTPS: true)
        let station = AirPortBaseStation(
            id: "00:11:22:33:44:55",
            name: "Studio Express",
            modelIdentifier: "AirPort10,115",
            ipAddress: "10.0.1.20",
            macAddress: "00:11:22:33:44:55",
            firmwareVersion: "7.8.1",
            airPlaySpeakerName: "Studio Speakers",
            connectionPath: .ethernet
        )
        let router = WebRequestRouter(
            authManager: auth,
            safetyGuard: DefaultSafetyGuard(),
            errorLogStore: FileErrorLogStore(),
            initialDevices: [station]
        )

        let htmlRes = await router.handle(WebHTTPRequest(method: "GET", path: "/"))
        #expect(htmlRes.statusCode == 200)
        let html = String(data: htmlRes.body, encoding: .utf8) ?? ""
        #expect(html.contains("rel=\"manifest\""))
        #expect(html.contains("apple-mobile-web-app-capable"))
        #expect(html.contains("color-scheme"))
        #expect(html.contains("<dialog"))

        let manifestRes = await router.handle(WebHTTPRequest(method: "GET", path: "/manifest.webmanifest"))
        #expect(manifestRes.statusCode == 200)
        #expect(String(data: manifestRes.body, encoding: .utf8)?.contains("\"display\": \"standalone\"") == true)

        let swRes = await router.handle(WebHTTPRequest(method: "GET", path: "/sw.js"))
        #expect(swRes.statusCode == 200)

        let iconRes = await router.handle(WebHTTPRequest(method: "GET", path: "/icon.svg"))
        #expect(iconRes.statusCode == 200)

        let unauthedTopo = await router.handle(WebHTTPRequest(method: "GET", path: "/api/topology"))
        #expect(unauthedTopo.statusCode == 401)

        let loginRes = await router.handle(WebHTTPRequest(method: "POST", path: "/api/auth/login", body: Data(#"{"password":"pwa-pass"}"#.utf8)))
        let cookiePair = String((loginRes.headers["Set-Cookie"] ?? "").split(separator: ";").first ?? "")
        let topoRes = await router.handle(WebHTTPRequest(method: "GET", path: "/api/topology", headers: ["Cookie": cookiePair]))
        #expect(topoRes.statusCode == 200)
        let topoText = String(data: topoRes.body, encoding: .utf8) ?? ""
        #expect(topoText.contains("Studio Express"))
        #expect(topoText.contains("wiredEthernet"))

        // Prevent iOS keyboard auto-zoom by keeping inputs at >= 16px.
        #expect(html.contains("font-size: 16px;"))
        // Verify /icon.png serves the macOS app icon.
        let pngIconRes = await router.handle(WebHTTPRequest(method: "GET", path: "/icon.png"))
        #expect(pngIconRes.statusCode == 200)

        // Verify uploaded random file is strictly rejected by firmware verification.
        let randomUpload = Data("%PDF-1.4\n".utf8) + Data(repeating: 0x42, count: 4096)
        let badFwRes = await router.handle(WebHTTPRequest(
            method: "POST",
            path: "/api/devices/00:11:22:33:44:55/firmware/verify-upload",
            headers: ["Cookie": cookiePair, "X-Filename": "random.pdf"],
            body: randomUpload
        ))
        #expect(badFwRes.statusCode == 200)
        let badFwText = String(data: badFwRes.body, encoding: .utf8) ?? ""
        #expect(badFwText.contains("\"isModelCompatible\":false"))
        #expect(badFwText.contains("\"isIntegrityVerified\":false"))
    }
}
