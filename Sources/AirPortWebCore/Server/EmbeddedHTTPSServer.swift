import Foundation
import AirPortCore

#if canImport(Network)
import Network
#endif

#if canImport(Security)
import Security
#endif

public protocol EmbeddedWebServerControlling: Sendable {
    func start(
        bindHost: String,
        port: UInt16,
        adminPassword: SecretValue,
        tlsProfile: TLSCertificateProfile,
        pkcs12Passphrase: SecretValue?,
        devices: [AirPortBaseStation]
    ) async throws -> URL

    func stop() async
    func updateDevices(_ devices: [AirPortBaseStation]) async
}

/// Self-contained in-process HTTPS server built on public Network.framework APIs.
public actor EmbeddedHTTPSServer: EmbeddedWebServerControlling {
    public static let defaultPort: UInt16 = 3232

    private let certManager: TLSCertificateManaging
    private let errorLogStore: ErrorLogStore
    private var router: WebRequestRouter?
    #if canImport(Network) && os(macOS)
    private var listener: NWListener?
    #endif
    private var activeURL: URL?

    public init(
        certManager: TLSCertificateManaging = DefaultTLSCertificateManager(),
        errorLogStore: ErrorLogStore = FileErrorLogStore()
    ) {
        self.certManager = certManager
        self.errorLogStore = errorLogStore
    }

    public static func validatePort(_ port: UInt16) throws {
        guard port >= 1024 && port <= 65535 else {
            throw UserFacingError.invalidInput(field: "Web UI Port", reason: "Choose a port between 1024 and 65535.")
        }
    }

    public func start(
        bindHost: String,
        port: UInt16,
        adminPassword: SecretValue,
        tlsProfile: TLSCertificateProfile,
        pkcs12Passphrase: SecretValue?,
        devices: [AirPortBaseStation]
    ) async throws -> URL {
        guard !adminPassword.isEmpty else {
            throw UserFacingError.webUIPasswordRequired()
        }
        try Self.validatePort(port)
        await stop()

        #if canImport(Network) && canImport(Security) && os(macOS)
        let validatedIdentity: ValidatedTLSIdentity
        switch tlsProfile.mode {
        case .automaticSelfSigned:
            validatedIdentity = try certManager.loadOrCreateAutomaticIdentity()
        case .customPEM:
            guard let certPath = tlsProfile.certificatePath, let keyPath = tlsProfile.privateKeyPath else {
                throw UserFacingError.tlsInvalidFormat(reason: "Select both a PEM certificate file and a private key file.")
            }
            validatedIdentity = try certManager.validatePEMPair(
                certificateURL: URL(fileURLWithPath: certPath),
                privateKeyURL: URL(fileURLWithPath: keyPath)
            )
        case .customPKCS12:
            guard let p12Path = tlsProfile.pkcs12Path else {
                throw UserFacingError.tlsInvalidFormat(reason: "Select a PKCS#12 (.p12/.pfx) certificate bundle.")
            }
            validatedIdentity = try certManager.validatePKCS12(
                bundleURL: URL(fileURLWithPath: p12Path),
                passphrase: pkcs12Passphrase
            )
        }

        guard let secIdentity = validatedIdentity.secIdentity,
              let nwIdentity = sec_identity_create(secIdentity) else {
            throw UserFacingError.tlsInvalidFormat(reason: "Unable to initialize TLS identity for the embedded Web UI.")
        }

        let tlsOptions = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tlsOptions.securityProtocolOptions, nwIdentity)
        let parameters = NWParameters(tls: tlsOptions, tcp: NWProtocolTCP.Options())
        parameters.allowLocalEndpointReuse = true

        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            throw UserFacingError.invalidInput(field: "Web UI Port", reason: "Choose a port between 1024 and 65535.")
        }

        let isLocalhostOnly = (bindHost == "127.0.0.1" || bindHost == "::1" || bindHost.lowercased() == "localhost")
        if isLocalhostOnly {
            parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: nwPort)
        }

        let listener: NWListener
        do {
            listener = try NWListener(using: parameters, on: nwPort)
        } catch {
            throw UserFacingError.webUIPortInUse(port: port)
        }

        let safetyGuard = DefaultSafetyGuard()
        let auth = WebAuthManager(adminPassword: adminPassword, isHTTPS: true)
        let router = WebRequestRouter(
            authManager: auth,
            safetyGuard: safetyGuard,
            errorLogStore: errorLogStore,
            initialDevices: devices
        )
        self.router = router

        listener.newConnectionHandler = { [router] connection in
            connection.start(queue: .global(qos: .userInitiated))
            Self.handleConnection(connection, router: router)
        }

        let readyURL = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
            final class ContinuationBox: @unchecked Sendable {
                private let lock = NSLock()
                private var resumed = false
                let continuation: CheckedContinuation<URL, Error>
                init(_ continuation: CheckedContinuation<URL, Error>) { self.continuation = continuation }
                func resume(with result: Result<URL, Error>) {
                    lock.lock()
                    defer { lock.unlock() }
                    guard !resumed else { return }
                    resumed = true
                    continuation.resume(with: result)
                }
            }
            let box = ContinuationBox(continuation)

            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let displayHost = isLocalhostOnly ? "127.0.0.1" : (Self.primaryLANIPv4Address() ?? "127.0.0.1")
                    let url = URL(string: "https://\(displayHost):\(port)")!
                    box.resume(with: .success(url))
                case .failed(let error):
                    if case .posix(let code) = error, code == .EADDRINUSE {
                        box.resume(with: .failure(UserFacingError.webUIPortInUse(port: port)))
                    } else {
                        box.resume(with: .failure(UserFacingError.unexpected(operation: "starting the embedded Web UI on port \(port)")))
                    }
                case .cancelled:
                    box.resume(with: .failure(UserFacingError.unexpected(operation: "starting the embedded Web UI")))
                default:
                    break
                }
            }

            listener.start(queue: .global(qos: .userInitiated))
        }

        self.listener = listener
        self.activeURL = readyURL
        return readyURL
        #else
        throw UserFacingError.unexpected(operation: "starting the embedded HTTPS server on this platform")
        #endif
    }

    public func stop() async {
        #if canImport(Network) && os(macOS)
        listener?.cancel()
        listener = nil
        #endif
        router = nil
        activeURL = nil
    }

    public func updateDevices(_ devices: [AirPortBaseStation]) async {
        await router?.updateDevices(devices)
    }

    public static func parseHTTPRequest(_ data: Data, clientIP: String = "127.0.0.1") -> WebHTTPRequest? {
        guard let separator = data.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        guard let headerString = String(data: data[data.startIndex..<separator.lowerBound], encoding: .utf8) else { return nil }
        let lines = headerString.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return nil }
        let parts = requestLine.split(separator: " ", maxSplits: 2)
        guard parts.count >= 2 else { return nil }

        let method = String(parts[0])
        let path = String(parts[1])
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[line.startIndex..<colon].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }
        let body = Data(data[separator.upperBound..<data.endIndex])
        return WebHTTPRequest(method: method, path: path, headers: headers, body: body, clientIP: clientIP)
    }

    public static func serializeHTTPResponse(_ response: WebHTTPResponse) -> Data {
        let reason: String
        switch response.statusCode {
        case 200: reason = "OK"
        case 400: reason = "Bad Request"
        case 401: reason = "Unauthorized"
        case 404: reason = "Not Found"
        case 409: reason = "Conflict"
        case 429: reason = "Too Many Requests"
        default: reason = "Error"
        }
        var lines = ["HTTP/1.1 \(response.statusCode) \(reason)"]
        var headers = response.headers
        headers["Content-Length"] = String(response.body.count)
        headers["Connection"] = "close"
        for (k, v) in headers.sorted(by: { $0.key < $1.key }) {
            lines.append("\(k): \(v)")
        }
        var output = Data((lines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        output.append(response.body)
        return output
    }

    #if canImport(Network) && os(macOS)
    private static func handleConnection(_ connection: NWConnection, router: WebRequestRouter) {
        let clientIP: String
        if case .hostPort(let host, _) = connection.endpoint {
            clientIP = "\(host)"
        } else {
            clientIP = "127.0.0.1"
        }

        receiveCompleteRequest(connection: connection, buffer: Data(), clientIP: clientIP, router: router)
    }

    private static func receiveCompleteRequest(
        connection: NWConnection,
        buffer: Data,
        clientIP: String,
        router: WebRequestRouter
    ) {
        let maxRequestBytes = 16 * 1024 * 1024
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { chunk, _, isComplete, error in
            var accumulated = buffer
            if let chunk, !chunk.isEmpty {
                accumulated.append(chunk)
            }
            if accumulated.count > maxRequestBytes {
                connection.cancel()
                return
            }

            if let headerEnd = accumulated.range(of: Data("\r\n\r\n".utf8)) {
                let expectedBody = contentLength(fromHeaderBytes: accumulated[accumulated.startIndex..<headerEnd.lowerBound])
                let receivedBody = accumulated.count - headerEnd.upperBound
                if receivedBody >= expectedBody || isComplete || error != nil {
                    guard let request = parseHTTPRequest(accumulated, clientIP: clientIP) else {
                        connection.cancel()
                        return
                    }
                    Task {
                        let response = await router.handle(request)
                        let bytes = serializeHTTPResponse(response)
                        connection.send(content: bytes, completion: .contentProcessed { _ in
                            connection.cancel()
                        })
                    }
                    return
                }
            } else if isComplete || error != nil {
                connection.cancel()
                return
            }

            receiveCompleteRequest(connection: connection, buffer: accumulated, clientIP: clientIP, router: router)
        }
    }

    private static func contentLength(fromHeaderBytes data: Data.SubSequence) -> Int {
        guard let text = String(data: data, encoding: .utf8) else { return 0 }
        for line in text.components(separatedBy: "\r\n") {
            let lower = line.lowercased()
            if lower.hasPrefix("content-length:") {
                let raw = line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)
                return max(0, Int(raw) ?? 0)
            }
        }
        return 0
    }
    #endif

    public static func primaryLANIPv4Address() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family
            guard addrFamily == UInt8(AF_INET) else { continue }
            let name = String(cString: interface.ifa_name)
            guard name.hasPrefix("en") else { continue }
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            getnameinfo(
                interface.ifa_addr,
                socklen_t(interface.ifa_addr.pointee.sa_len),
                &hostname,
                socklen_t(hostname.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            let utf8Bytes = hostname.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }
            let candidate = String(decoding: utf8Bytes, as: UTF8.self)
            if !candidate.isEmpty && !candidate.hasPrefix("127.") {
                address = candidate
                break
            }
        }
        return address
    }
}
