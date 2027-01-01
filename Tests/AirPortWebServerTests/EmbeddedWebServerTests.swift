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
}
