import Foundation

#if canImport(Network)
import Network
#endif

/// Evaluates whether a discovered AirPort model and firmware belong to the supported 7.x family.
public enum HardwareSupportEvaluator {
    public static func isSupported(modelIdentifier: String, firmwareVersion: String) -> Bool {
        guard let major = firmwareVersion.split(separator: ".").first, let majorNum = Int(major) else {
            return false
        }
        return majorNum >= 7
    }

    public static func validateSupport(modelIdentifier: String, firmwareVersion: String) throws {
        if !isSupported(modelIdentifier: modelIdentifier, firmwareVersion: firmwareVersion) {
            throw UserFacingError.unsupportedLegacyModel(model: modelIdentifier, firmware: firmwareVersion)
        }
    }
}

public struct ACPSession: Sendable, Equatable {
    public let deviceId: String
    public let host: String
    public let port: UInt16
    public let modelIdentifier: String
    public let firmwareVersion: String
    public let sessionKey: Data
    public let openedAt: Date

    public init(
        deviceId: String,
        host: String,
        port: UInt16 = ACPPacket.defaultPort,
        modelIdentifier: String,
        firmwareVersion: String,
        sessionKey: Data,
        openedAt: Date = Date()
    ) {
        self.deviceId = deviceId
        self.host = host
        self.port = port
        self.modelIdentifier = modelIdentifier
        self.firmwareVersion = firmwareVersion
        self.sessionKey = sessionKey
        self.openedAt = openedAt
    }
}

public protocol ACPClient: Sendable {
    func connect(host: String, port: UInt16, deviceId: String, modelIdentifier: String, firmwareVersion: String, password: SecretValue) async throws -> ACPSession
    func readProperties(session: ACPSession) async throws -> [String: ACPPropertyValue]
    func writeProperties(session: ACPSession, updates: [String: ACPPropertyValue], confirmationToken: String) async throws
    func restart(session: ACPSession, confirmationToken: String) async throws
    func restoreDefaults(session: ACPSession, confirmationToken: String) async throws
    func readDeviceLogs(session: ACPSession) async throws -> [String]
}

/// Public Network.framework TCP port 5009 ACP client with read-only default safety and redacted error logging.
public final class TCPACPClient: ACPClient, @unchecked Sendable {
    private let safetyGuard: SafetyGuard
    private let errorLogStore: ErrorLogStore
    private let timeoutSeconds: TimeInterval

    public init(
        safetyGuard: SafetyGuard,
        errorLogStore: ErrorLogStore,
        timeoutSeconds: TimeInterval = 8.0
    ) {
        self.safetyGuard = safetyGuard
        self.errorLogStore = errorLogStore
        self.timeoutSeconds = timeoutSeconds
    }

    public func connect(
        host: String,
        port: UInt16 = ACPPacket.defaultPort,
        deviceId: String,
        modelIdentifier: String,
        firmwareVersion: String,
        password: SecretValue
    ) async throws -> ACPSession {
        try HardwareSupportEvaluator.validateSupport(modelIdentifier: modelIdentifier, firmwareVersion: firmwareVersion)

        let sessionKey = ACPCrypto.deriveSessionKey(password: password)
        let authPacket = ACPPacket(command: .auth, body: sessionKey)

        do {
            let response = try await sendPacket(authPacket, to: host, port: port)
            if response.status != 0 {
                let err = UserFacingError.invalidPassword()
                await errorLogStore.recordError(
                    operation: "acp.connect",
                    deviceIdentifier: deviceId,
                    error: err,
                    diagnosticDetail: "ACP auth rejected with status \(response.status) for host \(host):\(port)"
                )
                throw err
            }
            return ACPSession(
                deviceId: deviceId,
                host: host,
                port: port,
                modelIdentifier: modelIdentifier,
                firmwareVersion: firmwareVersion,
                sessionKey: sessionKey
            )
        } catch let userError as UserFacingError {
            throw userError
        } catch {
            let err = UserFacingError.deviceUnreachable(host: host)
            await errorLogStore.recordError(
                operation: "acp.connect",
                deviceIdentifier: deviceId,
                error: err,
                diagnosticDetail: "Transport failure connecting to \(host):\(port): \(String(describing: error))"
            )
            throw err
        }
    }

    public func readProperties(session: ACPSession) async throws -> [String: ACPPropertyValue] {
        let packet = ACPPacket(command: .getProperty, body: Data())
        let response = try await sendPacket(packet, to: session.host, port: session.port)
        let decrypted = ACPCrypto.transformPayload(response.body, key: session.sessionKey)
        return try ACPPropertyCodec.decode(decrypted)
    }

    public func writeProperties(session: ACPSession, updates: [String: ACPPropertyValue], confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .applyConfiguration)
        let encoded = try ACPPropertyCodec.encode(updates)
        let encrypted = ACPCrypto.transformPayload(encoded, key: session.sessionKey)
        let packet = ACPPacket(command: .setProperty, elementCount: UInt32(updates.count), body: encrypted)
        _ = try await sendPacket(packet, to: session.host, port: session.port)
    }

    public func restart(session: ACPSession, confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .restart)
        let packet = ACPPacket(command: .restart)
        _ = try await sendPacket(packet, to: session.host, port: session.port)
    }

    public func restoreDefaults(session: ACPSession, confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .restoreDefaults)
        let packet = ACPPacket(command: .factoryReset)
        _ = try await sendPacket(packet, to: session.host, port: session.port)
    }

    public func readDeviceLogs(session: ACPSession) async throws -> [String] {
        let packet = ACPPacket(command: .getDeviceLog)
        let response = try await sendPacket(packet, to: session.host, port: session.port)
        let decrypted = ACPCrypto.transformPayload(response.body, key: session.sessionKey)
        let text = String(data: decrypted, encoding: .utf8) ?? ""
        return text.components(separatedBy: .newlines).filter { !$0.isEmpty }
    }

    private func sendPacket(_ packet: ACPPacket, to host: String, port: UInt16) async throws -> ACPPacket {
        #if canImport(Network)
        let encoded = packet.encode()
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port) ?? 5009)
        let connection = NWConnection(to: endpoint, using: .tcp)

        return try await withCheckedThrowingContinuation { continuation in
            let queue = DispatchQueue(label: "com.airportexpress.acp")
            final class ResumeGuard: @unchecked Sendable {
                private let lock = NSLock()
                private var done = false
                func claim() -> Bool {
                    lock.lock()
                    defer { lock.unlock() }
                    if done { return false }
                    done = true
                    return true
                }
            }
            let guardObj = ResumeGuard()

            queue.asyncAfter(deadline: .now() + timeoutSeconds) {
                if guardObj.claim() {
                    connection.cancel()
                    continuation.resume(throwing: UserFacingError.connectionTimedOut())
                }
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: encoded, completion: .contentProcessed { sendErr in
                        if let sendErr {
                            if guardObj.claim() {
                                connection.cancel()
                                continuation.resume(throwing: sendErr)
                            }
                            return
                        }
                        connection.receive(minimumIncompleteLength: ACPPacket.headerSize, maximumLength: 65_536) { data, _, _, recvErr in
                            defer { connection.cancel() }
                            if let recvErr {
                                if guardObj.claim() { continuation.resume(throwing: recvErr) }
                                return
                            }
                            guard let data, !data.isEmpty else {
                                if guardObj.claim() { continuation.resume(throwing: ACPProtocolError.packetTooShort) }
                                return
                            }
                            do {
                                let decoded = try ACPPacket.decode(data)
                                if guardObj.claim() { continuation.resume(returning: decoded) }
                            } catch {
                                if guardObj.claim() { continuation.resume(throwing: error) }
                            }
                        }
                    })
                case .failed(let err):
                    if guardObj.claim() {
                        connection.cancel()
                        continuation.resume(throwing: err)
                    }
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
        #else
        throw UserFacingError.unexpected(operation: "connecting to \(host):\(port) on this platform")
        #endif
    }
}
