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
    public let macAddress: String?
    public let headerKey: Data
    public let openedAt: Date

    public init(
        deviceId: String,
        host: String,
        port: UInt16 = ACPPacket.defaultPort,
        modelIdentifier: String,
        firmwareVersion: String,
        macAddress: String? = nil,
        headerKey: Data,
        openedAt: Date = Date()
    ) {
        self.deviceId = deviceId
        self.host = host
        self.port = port
        self.modelIdentifier = modelIdentifier
        self.firmwareVersion = firmwareVersion
        self.macAddress = macAddress
        self.headerKey = headerKey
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

/// Real AirPort 7.x ACP client over TCP port 5009 using public Network.framework APIs.
public final class TCPACPClient: ACPClient, @unchecked Sendable {
    private let safetyGuard: SafetyGuard
    private let errorLogStore: ErrorLogStore
    private let timeoutSeconds: TimeInterval

    public init(
        safetyGuard: SafetyGuard,
        errorLogStore: ErrorLogStore,
        timeoutSeconds: TimeInterval = 10.0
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
        let headerKey = ACPCrypto.makeHeaderKey(password: password)
        let probeKeys = [ACPPropertyKey.baseStationName, ACPPropertyKey.modelCode, ACPPropertyKey.firmwareVersion, ACPPropertyKey.wanMAC]
        let body = ACPWireElement.encodeGetPropRequest(names: probeKeys)
        let packet = ACPPacket(flags: 4, command: .getProperty, headerKey: headerKey, body: body)

        do {
            let (errorCode, elements) = try await sendACPStream(packet, to: host, port: port)
            if errorCode == ACPPacket.errWrongPassword {
                let err = UserFacingError.invalidPassword()
                await errorLogStore.recordError(
                    operation: "acp.connect",
                    deviceIdentifier: deviceId,
                    error: err,
                    diagnosticDetail: "ACP getprop auth failed with 0xFFFFFFF0 at \(host):\(port)"
                )
                throw err
            }
            if errorCode != 0 {
                let err = UserFacingError.unexpected(operation: "connecting to the base station")
                await errorLogStore.recordError(
                    operation: "acp.connect",
                    deviceIdentifier: deviceId,
                    error: err,
                    diagnosticDetail: String(format: "ACP reply errorCode 0x%08X from %@:%d", errorCode, host, port)
                )
                throw err
            }

            var resolvedModel = modelIdentifier
            var resolvedFirmware = firmwareVersion
            var resolvedMAC: String?

            for el in elements where (el.flags & 1) == 0 {
                let decoded = ACPPropertyValue.fromWireBytes(el.data, forKey: el.name)
                switch el.name {
                case ACPPropertyKey.modelCode:
                    if case let .uint32(code) = decoded {
                        resolvedModel = "AirPort10,\(code)"
                    }
                case ACPPropertyKey.firmwareVersion:
                    if case let .string(fw) = decoded, !fw.isEmpty {
                        resolvedFirmware = fw
                    }
                case ACPPropertyKey.wanMAC:
                    if case let .string(mac) = decoded {
                        resolvedMAC = mac
                    }
                default:
                    break
                }
            }

            try HardwareSupportEvaluator.validateSupport(modelIdentifier: resolvedModel, firmwareVersion: resolvedFirmware)

            return ACPSession(
                deviceId: resolvedMAC ?? deviceId,
                host: host,
                port: port,
                modelIdentifier: resolvedModel,
                firmwareVersion: resolvedFirmware,
                macAddress: resolvedMAC,
                headerKey: headerKey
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
        let body = ACPWireElement.encodeGetPropRequest(names: ACPPropertyKey.standardReadKeys)
        let packet = ACPPacket(flags: 4, command: .getProperty, headerKey: session.headerKey, body: body)
        let (errorCode, elements) = try await sendACPStream(packet, to: session.host, port: session.port)
        if errorCode == ACPPacket.errWrongPassword {
            throw UserFacingError.invalidPassword()
        }
        var props: [String: ACPPropertyValue] = [:]
        for el in elements where (el.flags & 1) == 0 {
            props[el.name] = ACPPropertyValue.fromWireBytes(el.data, forKey: el.name)
        }
        return props
    }

    /// Writes ONE property per TCP connection to avoid NetBSD ACPd unaligned-word crashes on multi-element writes.
    public func writeProperties(session: ACPSession, updates: [String: ACPPropertyValue], confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .applyConfiguration)
        for key in updates.keys.sorted() {
            guard let value = updates[key] else { continue }
            let wireElement = ACPWireElement(name: key, flags: 0, data: value.toWireBytes()).encode()
            let packet = ACPPacket(flags: 0, command: .setProperty, headerKey: session.headerKey, body: wireElement)
            let (errorCode, _) = try await sendACPStream(packet, to: session.host, port: session.port)
            if errorCode == ACPPacket.errWrongPassword {
                throw UserFacingError.invalidPassword()
            }
            if errorCode != 0 {
                let err = UserFacingError.unexpected(operation: "saving setting \(key)")
                await errorLogStore.recordError(
                    operation: "acp.setprop",
                    deviceIdentifier: session.deviceId,
                    error: err,
                    diagnosticDetail: String(format: "setprop %@ rejected with 0x%08X", key, errorCode)
                )
                throw err
            }
        }
    }

    public func restart(session: ACPSession, confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .restart)
        let wireElement = ACPWireElement(name: ACPPropertyKey.reboot, flags: 0, data: ACPPropertyValue.uint32(0).toWireBytes()).encode()
        let packet = ACPPacket(flags: 0, command: .setProperty, headerKey: session.headerKey, body: wireElement)
        _ = try? await sendACPStream(packet, to: session.host, port: session.port)
    }

    public func restoreDefaults(session: ACPSession, confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .restoreDefaults)
        // Factory reset uses dedicated ACP RPC; guarded behind explicit confirmation.
        let packet = ACPPacket(flags: 0, command: .rpc, headerKey: session.headerKey, body: Data())
        _ = try? await sendACPStream(packet, to: session.host, port: session.port)
    }

    public func readDeviceLogs(session: ACPSession) async throws -> [String] {
        let body = ACPWireElement.encodeGetPropRequest(names: ["logS"])
        let packet = ACPPacket(flags: 4, command: .getProperty, headerKey: session.headerKey, body: body)
        let (_, elements) = try await sendACPStream(packet, to: session.host, port: session.port)
        if let first = elements.first, (first.flags & 1) == 0 {
            let text = String(data: first.data, encoding: .utf8) ?? ""
            return text.components(separatedBy: .newlines).filter { !$0.isEmpty }
        }
        return []
    }

    /// Sends an ACP request and reads the 128-byte reply header followed by streamed `!4s2I` elements until `\0\0\0\0` or EOF.
    private func sendACPStream(_ packet: ACPPacket, to host: String, port: UInt16) async throws -> (UInt32, [ACPWireElement]) {
        #if canImport(Network)
        let encoded = packet.encode()
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port) ?? 5009)
        let connection = NWConnection(to: endpoint, using: .tcp)

        return try await withCheckedThrowingContinuation { continuation in
            let queue = DispatchQueue(label: "com.airportexpress.acp")
            final class StreamState: @unchecked Sendable {
                private let lock = NSLock()
                private var done = false
                var buffer = Data()
                var headerParsed = false
                var errorCode: UInt32 = 0
                var expectedBodySize: Int = 0

                func finish(_ block: () -> Void) {
                    lock.lock()
                    defer { lock.unlock() }
                    guard !done else { return }
                    done = true
                    block()
                }
            }
            let state = StreamState()

            queue.asyncAfter(deadline: .now() + timeoutSeconds) {
                state.finish {
                    connection.cancel()
                    continuation.resume(throwing: UserFacingError.connectionTimedOut())
                }
            }

            @Sendable func checkCompleteAndReadMore() {
                if !state.headerParsed && state.buffer.count >= ACPPacket.headerSize {
                    do {
                        let hdr = try ACPPacket.decodeHeader(state.buffer, validateChecksum: false)
                        state.headerParsed = true
                        state.errorCode = hdr.errorCode
                        state.expectedBodySize = hdr.bodySize
                        state.buffer = Data(state.buffer.dropFirst(ACPPacket.headerSize))
                        if hdr.errorCode != 0 {
                            state.finish {
                                connection.cancel()
                                continuation.resume(returning: (hdr.errorCode, []))
                            }
                            return
                        }
                    } catch {
                        state.finish {
                            connection.cancel()
                            continuation.resume(throwing: error)
                        }
                        return
                    }
                }

                if state.headerParsed {
                    var offset = 0
                    var reachedEnd = (state.expectedBodySize > 0 && state.buffer.count >= state.expectedBodySize)
                    while offset + ACPWireElement.headerSize <= state.buffer.count {
                        let nameBytes = Array(state.buffer[offset..<(offset + 4)])
                        let size = Int(
                            (UInt32(state.buffer[offset + 8]) << 24) |
                            (UInt32(state.buffer[offset + 9]) << 16) |
                            (UInt32(state.buffer[offset + 10]) << 8) |
                            UInt32(state.buffer[offset + 11])
                        )
                        if nameBytes == [0, 0, 0, 0] && offset + ACPWireElement.headerSize + size <= state.buffer.count {
                            reachedEnd = true
                            break
                        }
                        offset += ACPWireElement.headerSize + size
                    }
                    if reachedEnd {
                        let elements = ACPWireElement.decodeStream(state.buffer)
                        state.finish {
                            connection.cancel()
                            continuation.resume(returning: (state.errorCode, elements))
                        }
                        return
                    }
                }

                connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, isComplete, recvErr in
                    if let data, !data.isEmpty {
                        state.buffer.append(data)
                    }
                    if isComplete || recvErr != nil {
                        if state.headerParsed {
                            let elements = ACPWireElement.decodeStream(state.buffer)
                            state.finish {
                                connection.cancel()
                                continuation.resume(returning: (state.errorCode, elements))
                            }
                        } else {
                            state.finish {
                                connection.cancel()
                                continuation.resume(throwing: recvErr ?? ACPProtocolError.packetTooShort)
                            }
                        }
                        return
                    }
                    checkCompleteAndReadMore()
                }
            }

            connection.stateUpdateHandler = { connState in
                switch connState {
                case .ready:
                    connection.send(content: encoded, completion: .contentProcessed { sendErr in
                        if let sendErr {
                            state.finish {
                                connection.cancel()
                                continuation.resume(throwing: sendErr)
                            }
                            return
                        }
                        checkCompleteAndReadMore()
                    })
                case .waiting(let err):
                    let msg = String(describing: err)
                    if msg.contains("Policy") || msg.contains("denied") || msg.contains("50") {
                        state.finish {
                            connection.cancel()
                            continuation.resume(throwing: UserFacingError(
                                code: "LOCAL_NETWORK_PERMISSION",
                                userTitle: "Local Network Access Required",
                                userMessage: "macOS blocked this connection to your local network.",
                                nextStep: "Allow Tarmac in System Settings > Privacy & Security > Local Network, then try again."
                            ))
                        }
                    }
                case .failed(let err):
                    state.finish {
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
