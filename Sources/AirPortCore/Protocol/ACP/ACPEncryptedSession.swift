import Foundation
import CryptoKit

#if canImport(CommonCrypto)
import CommonCrypto
#endif

#if canImport(Network)
import Network
#endif

/// Pure-Swift unsigned arbitrary-precision integer (little-endian base 2^32 limbs)
/// used for clean-room AppleSRP SRP-6a modular arithmetic.
public struct SRPBigUInt: Sendable, Equatable, Comparable {
    // Little-endian limbs: limbs[0] is the least significant 32-bit word.
    var limbs: [UInt32]

    public static let zero = SRPBigUInt(limbs: [])
    public static let one = SRPBigUInt(limbs: [1])

    public init(limbs: [UInt32]) {
        var normalized = limbs
        while let last = normalized.last, last == 0 {
            normalized.removeLast()
        }
        self.limbs = normalized
    }

    public init(_ value: UInt64) {
        if value == 0 {
            self.limbs = []
        } else if value <= 0xFFFF_FFFF {
            self.limbs = [UInt32(value)]
        } else {
            self.limbs = [UInt32(value & 0xFFFF_FFFF), UInt32(value >> 32)]
        }
    }

    public init(bigEndianBytes data: Data) {
        let bytes = Array(data)
        guard !bytes.isEmpty else {
            self.init(limbs: [])
            return
        }
        var out: [UInt32] = []
        var idx = bytes.count
        while idx > 0 {
            let start = max(0, idx - 4)
            var word: UInt32 = 0
            for i in start..<idx {
                word = (word << 8) | UInt32(bytes[i])
            }
            out.append(word)
            idx = start
        }
        self.init(limbs: out)
    }

    public var isZero: Bool { limbs.isEmpty }

    public var bitLength: Int {
        guard let top = limbs.last else { return 0 }
        return (limbs.count - 1) * 32 + (32 - top.leadingZeroBitCount)
    }

    public func toBigEndianBytes() -> Data {
        guard !limbs.isEmpty else { return Data([0]) }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(limbs.count * 4)
        for i in stride(from: limbs.count - 1, through: 0, by: -1) {
            let w = limbs[i]
            bytes.append(UInt8((w >> 24) & 0xFF))
            bytes.append(UInt8((w >> 16) & 0xFF))
            bytes.append(UInt8((w >> 8) & 0xFF))
            bytes.append(UInt8(w & 0xFF))
        }
        var start = 0
        while start < bytes.count - 1 && bytes[start] == 0 {
            start += 1
        }
        return Data(bytes[start..<bytes.count])
    }

    public func toPaddedBigEndianBytes(length: Int) -> Data {
        let raw = toBigEndianBytes()
        if raw.count >= length {
            return Data(raw.suffix(length))
        }
        return Data(count: length - raw.count) + raw
    }

    public static func < (lhs: SRPBigUInt, rhs: SRPBigUInt) -> Bool {
        if lhs.limbs.count != rhs.limbs.count {
            return lhs.limbs.count < rhs.limbs.count
        }
        for i in stride(from: lhs.limbs.count - 1, through: 0, by: -1) {
            if lhs.limbs[i] != rhs.limbs[i] {
                return lhs.limbs[i] < rhs.limbs[i]
            }
        }
        return false
    }

    public static func + (lhs: SRPBigUInt, rhs: SRPBigUInt) -> SRPBigUInt {
        let maxCount = max(lhs.limbs.count, rhs.limbs.count)
        var out: [UInt32] = []
        out.reserveCapacity(maxCount + 1)
        var carry: UInt64 = 0
        for i in 0..<maxCount {
            let a = i < lhs.limbs.count ? UInt64(lhs.limbs[i]) : 0
            let b = i < rhs.limbs.count ? UInt64(rhs.limbs[i]) : 0
            let sum = a + b + carry
            out.append(UInt32(sum & 0xFFFF_FFFF))
            carry = sum >> 32
        }
        if carry > 0 {
            out.append(UInt32(carry))
        }
        return SRPBigUInt(limbs: out)
    }

    /// Returns `lhs - rhs` assuming `lhs >= rhs`.
    public static func - (lhs: SRPBigUInt, rhs: SRPBigUInt) -> SRPBigUInt {
        precondition(lhs >= rhs, "SRPBigUInt underflow")
        var out = lhs.limbs
        var borrow: Int64 = 0
        for i in 0..<out.count {
            let a = Int64(out[i])
            let b = i < rhs.limbs.count ? Int64(rhs.limbs[i]) : 0
            var diff = a - b - borrow
            if diff < 0 {
                diff += 0x1_0000_0000
                borrow = 1
            } else {
                borrow = 0
            }
            out[i] = UInt32(diff)
        }
        return SRPBigUInt(limbs: out)
    }

    public static func * (lhs: SRPBigUInt, rhs: SRPBigUInt) -> SRPBigUInt {
        if lhs.isZero || rhs.isZero { return .zero }
        var out = [UInt64](repeating: 0, count: lhs.limbs.count + rhs.limbs.count)
        for i in 0..<lhs.limbs.count {
            var carry: UInt64 = 0
            let a = UInt64(lhs.limbs[i])
            for j in 0..<rhs.limbs.count {
                let prod = a * UInt64(rhs.limbs[j]) + out[i + j] + carry
                out[i + j] = prod & 0xFFFF_FFFF
                carry = prod >> 32
            }
            if carry > 0 {
                out[i + rhs.limbs.count] += carry
            }
        }
        return SRPBigUInt(limbs: out.map { UInt32($0 & 0xFFFF_FFFF) })
    }

    public func shiftedLeft(byBits bits: Int) -> SRPBigUInt {
        guard !isZero, bits > 0 else { return self }
        let wordShift = bits / 32
        let bitShift = bits % 32
        var out = [UInt32](repeating: 0, count: wordShift)
        if bitShift == 0 {
            out.append(contentsOf: limbs)
        } else {
            var carry: UInt32 = 0
            for w in limbs {
                out.append((w << bitShift) | carry)
                carry = w >> (32 - bitShift)
            }
            if carry > 0 {
                out.append(carry)
            }
        }
        return SRPBigUInt(limbs: out)
    }

    private func bit(at index: Int) -> Bool {
        let wordIdx = index / 32
        guard wordIdx < limbs.count else { return false }
        let bitIdx = index % 32
        return (limbs[wordIdx] & (1 << bitIdx)) != 0
    }

    /// Computes `self % modulus` using binary long division (shift-and-subtract).
    public func modulo(_ modulus: SRPBigUInt) -> SRPBigUInt {
        precondition(!modulus.isZero, "SRPBigUInt modulo by zero")
        if self < modulus { return self }
        var remainder = self
        let modBits = modulus.bitLength
        var shift = remainder.bitLength - modBits
        while shift >= 0 && remainder >= modulus {
            let candidate = modulus.shiftedLeft(byBits: shift)
            if remainder >= candidate {
                remainder = remainder - candidate
            }
            shift -= 1
        }
        return remainder
    }

    public func modPow(_ exponent: SRPBigUInt, modulus: SRPBigUInt) -> SRPBigUInt {
        precondition(!modulus.isZero, "SRPBigUInt modPow modulus is zero")
        if modulus == .one { return .zero }
        var result = SRPBigUInt.one
        var base = self.modulo(modulus)
        let bits = exponent.bitLength
        for i in 0..<bits {
            if exponent.bit(at: i) {
                result = (result * base).modulo(modulus)
            }
            if i + 1 < bits {
                base = (base * base).modulo(modulus)
            }
        }
        return result
    }
}

public enum ACPEncryptedSessionError: Error, Sendable, Equatable {
    case invalidSRPChallenge
    case invalidSRPResponse
    case cryptoFailure(Int32)
    case rpcFailed(String, Int)
    case transportUnavailable
}

/// Clean-room AppleSRP SRP-6a handshake and PBKDF2-HMAC-SHA1 key derivation.
public enum AppleSRP {
    public static let defaultClientToken = Data([
        0x0E, 0x39, 0xF8, 0x05, 0xC4, 0x01, 0x55, 0x4F,
        0x0C, 0xAC, 0x85, 0x7D, 0x86, 0x8A, 0xB5, 0x17,
        0x3E, 0x09, 0xC8, 0x35, 0xF4, 0x31, 0x65, 0x7F,
        0x3C, 0x9C, 0xB5, 0x6D, 0x96, 0x9A, 0xA5, 0x07
    ])

    private static let requestSalt = Data([
        0xF0, 0x72, 0xFA, 0x3F, 0x66, 0xB4, 0x10, 0xA1,
        0x35, 0xFA, 0xE8, 0xE6, 0xD1, 0xD4, 0x3D, 0x5F
    ])
    private static let responseSalt = Data([
        0xBD, 0x06, 0x82, 0xC9, 0xFE, 0x79, 0x32, 0x5B,
        0xC7, 0x36, 0x55, 0xF4, 0x17, 0x4B, 0x99, 0x6C
    ])

    private static func sha1(_ data: Data) -> Data {
        Data(Insecure.SHA1.hash(data: data))
    }

    private static func xorBytes(_ left: Data, _ right: Data) -> Data {
        let l = Array(left)
        let r = Array(right)
        precondition(l.count == r.count)
        return Data((0..<l.count).map { l[$0] ^ r[$0] })
    }

    private static func randomBytes(count: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        for i in 0..<count {
            bytes[i] = UInt8.random(in: 0...255)
        }
        return Data(bytes)
    }

    public static func mgf1SHA1(seed: Data, length: Int) -> Data {
        var out = Data()
        var counter: UInt32 = 0
        while out.count < length {
            var block = seed
            var be = counter.bigEndian
            withUnsafeBytes(of: &be) { block.append(contentsOf: $0) }
            out.append(sha1(block))
            counter += 1
        }
        return Data(out.prefix(length))
    }

    public static func computeClientProof(
        username: String,
        password: SecretValue,
        challenge: [String: CFB0Value]
    ) throws -> (publicKey: Data, clientProof: Data, sessionKey: Data) {
        let generatorBytes: Data
        if let genInt = challenge["generator"]?.uintValue {
            generatorBytes = Data([UInt8(genInt & 0xFF)])
        } else if let genData = challenge["generator"]?.bytesValue {
            generatorBytes = genData
        } else {
            throw ACPEncryptedSessionError.invalidSRPChallenge
        }

        guard let modulusBytes = challenge["modulus"]?.bytesValue,
              let saltBytes = challenge["salt"]?.bytesValue,
              let serverPublicBytes = challenge["publicKey"]?.bytesValue else {
            throw ACPEncryptedSessionError.invalidSRPChallenge
        }

        let n = SRPBigUInt(bigEndianBytes: modulusBytes)
        let g = SRPBigUInt(bigEndianBytes: generatorBytes)
        let bPub = SRPBigUInt(bigEndianBytes: serverPublicBytes)
        guard !n.isZero, !g.isZero, !bPub.isZero, bPub < n else {
            throw ACPEncryptedSessionError.invalidSRPChallenge
        }

        let nLen = (n.bitLength + 7) / 8
        let nBytes = n.toBigEndianBytes()
        let gPadded = g.toPaddedBigEndianBytes(length: nLen)
        let bPadded = bPub.toPaddedBigEndianBytes(length: nLen)

        let usernameBytes = Data(username.utf8)
        let passwordBytes = Data(password.unsafeRawValue.utf8)
        var identityInput = usernameBytes
        identityInput.append(UInt8(ascii: ":"))
        identityInput.append(passwordBytes)
        let identityHash = sha1(identityInput)

        var xInput = saltBytes
        xInput.append(identityHash)
        let x = SRPBigUInt(bigEndianBytes: sha1(xInput))
        let verifier = g.modPow(x, modulus: n)

        let a = SRPBigUInt(bigEndianBytes: randomBytes(count: nLen)) + SRPBigUInt(UInt64(n.bitLength))
        let aPub = g.modPow(a, modulus: n)
        guard !aPub.isZero else {
            throw ACPEncryptedSessionError.invalidSRPChallenge
        }
        let aBytes = aPub.toBigEndianBytes()
        let aPadded = aPub.toPaddedBigEndianBytes(length: nLen)

        let k = SRPBigUInt(bigEndianBytes: sha1(nBytes + gPadded))
        let u = SRPBigUInt(bigEndianBytes: sha1(aPadded + bPadded))
        guard !k.isZero, !u.isZero else {
            throw ACPEncryptedSessionError.invalidSRPChallenge
        }

        let kv = (k * verifier).modulo(n)
        let base = bPub >= kv ? (bPub - kv) : (bPub + n - kv)
        let exponent = a + (u * x)
        let sharedSecret = base.modPow(exponent, modulus: n)
        let sessionKey = mgf1SHA1(seed: sharedSecret.toBigEndianBytes(), length: 40)

        var proofInput = xorBytes(sha1(modulusBytes), sha1(generatorBytes))
        proofInput.append(sha1(usernameBytes))
        proofInput.append(saltBytes)
        proofInput.append(aBytes)
        proofInput.append(bPadded)
        proofInput.append(sessionKey)
        let clientProof = sha1(proofInput)

        return (
            publicKey: aPub.toPaddedBigEndianBytes(length: modulusBytes.count),
            clientProof: clientProof,
            sessionKey: sessionKey
        )
    }

    public static func deriveKeys(sessionKey: Data) throws -> (requestKey: Data, responseKey: Data) {
        let reqKey = try pbkdf2SHA1(password: sessionKey, salt: requestSalt, rounds: 5, keyLength: 16)
        let respKey = try pbkdf2SHA1(password: sessionKey, salt: responseSalt, rounds: 7, keyLength: 16)
        return (reqKey, respKey)
    }

    private static func pbkdf2SHA1(password: Data, salt: Data, rounds: UInt32, keyLength: Int) throws -> Data {
        #if canImport(CommonCrypto)
        var derived = [UInt8](repeating: 0, count: keyLength)
        let status = password.withUnsafeBytes { passPtr in
            salt.withUnsafeBytes { saltPtr in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    passPtr.bindMemory(to: Int8.self).baseAddress,
                    password.count,
                    saltPtr.bindMemory(to: UInt8.self).baseAddress,
                    salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1),
                    rounds,
                    &derived,
                    keyLength
                )
            }
        }
        guard status == kCCSuccess else {
            throw ACPEncryptedSessionError.cryptoFailure(status)
        }
        return Data(derived)
        #else
        throw ACPEncryptedSessionError.transportUnavailable
        #endif
    }
}

/// Stateful AES-128-CTR stream cipher matching AirPort 7.x encrypted ACP framing.
public final class ACPStreamCipher: @unchecked Sendable {
    private let key: [UInt8]
    private var counter: [UInt8]
    private var streamBlock: [UInt8] = [UInt8](repeating: 0, count: 16)
    private var streamOffset: Int = 0

    public init(key: Data, iv: Data) {
        precondition(key.count == 16, "AES-128 key must be 16 bytes")
        precondition(iv.count == 16, "AES-128 CTR IV must be 16 bytes")
        self.key = Array(key)
        self.counter = Array(iv)
    }

    public func crypt(_ input: Data) throws -> Data {
        let bytes = Array(input)
        var out = [UInt8]()
        out.reserveCapacity(bytes.count)
        for byte in bytes {
            if streamOffset == 0 {
                streamBlock = try encryptBlockAESECB(key: key, block: counter)
                incrementCounter()
            }
            out.append(byte ^ streamBlock[streamOffset])
            streamOffset = (streamOffset + 1) & 0x0F
        }
        return Data(out)
    }

    private func incrementCounter() {
        for i in stride(from: 15, through: 0, by: -1) {
            counter[i] = counter[i] &+ 1
            if counter[i] != 0 {
                break
            }
        }
    }

    private func encryptBlockAESECB(key: [UInt8], block: [UInt8]) throws -> [UInt8] {
        #if canImport(CommonCrypto)
        var out = [UInt8](repeating: 0, count: 16)
        var moved: size_t = 0
        let status = CCCrypt(
            CCOperation(kCCEncrypt),
            CCAlgorithm(kCCAlgorithmAES),
            CCOptions(kCCOptionECBMode),
            key,
            16,
            nil,
            block,
            16,
            &out,
            16,
            &moved
        )
        guard status == kCCSuccess, moved == 16 else {
            throw ACPEncryptedSessionError.cryptoFailure(status)
        }
        return out
        #else
        throw ACPEncryptedSessionError.transportUnavailable
        #endif
    }
}

/// Encrypted ACP transport executing SRP-6a auth + `acpd.parseDirtyPlist` / `acpd.setDirtyPlist`.
public enum ACPEncryptedTransport {
    public static func authenticateAndSendDirtyPlist(
        host: String,
        port: UInt16 = ACPPacket.defaultPort,
        password: SecretValue,
        headerKey: Data,
        dirtyPlist: [String: CFB0Value],
        dryRunOnly: Bool = false,
        timeoutSeconds: TimeInterval = 15.0
    ) async throws {
        #if canImport(Network)
        let conn = AsyncTCPConnection(host: host, port: port, timeoutSeconds: timeoutSeconds)
        try await conn.connect()
        defer { conn.close() }

        // Step 1: SRP challenge request (state = 1).
        let req1Body = CFB0Encoder.encode(.dictionary([
            "state": .uint(1),
            "username": .string("admin")
        ]))
        let req1Packet = ACPPacket(
            flags: 4,
            command: .auth,
            headerKey: AppleSRP.defaultClientToken,
            body: req1Body
        )
        try await conn.send(req1Packet.encode())

        let hdr1Data = try await conn.receiveExact(ACPPacket.headerSize)
        let hdr1 = try ACPPacket.decodeHeader(hdr1Data, validateChecksum: false)
        guard hdr1.errorCode == 0, hdr1.bodySize > 0 else {
            throw UserFacingError.invalidPassword()
        }
        let body1 = try await conn.receiveExact(hdr1.bodySize)
        guard let challenge = try CFB0Decoder.decode(body1).dictionaryValue else {
            throw ACPEncryptedSessionError.invalidSRPChallenge
        }

        // Step 2: SRP proof (state = 3).
        let srp = try AppleSRP.computeClientProof(username: "admin", password: password, challenge: challenge)
        var reqIVBytes = [UInt8](repeating: 0, count: 16)
        for i in 0..<16 { reqIVBytes[i] = UInt8.random(in: 0...255) }
        let requestIV = Data(reqIVBytes)

        let req2Body = CFB0Encoder.encode(.dictionary([
            "iv": .bytes(requestIV),
            "publicKey": .bytes(srp.publicKey),
            "state": .uint(3),
            "response": .bytes(srp.clientProof)
        ]))
        let req2Packet = ACPPacket(
            flags: 4,
            command: .auth,
            headerKey: AppleSRP.defaultClientToken,
            body: req2Body
        )
        try await conn.send(req2Packet.encode())

        let hdr2Data = try await conn.receiveExact(ACPPacket.headerSize)
        let hdr2 = try ACPPacket.decodeHeader(hdr2Data, validateChecksum: false)
        guard hdr2.errorCode == 0, hdr2.bodySize > 0 else {
            throw UserFacingError.invalidPassword()
        }
        let body2 = try await conn.receiveExact(hdr2.bodySize)
        guard let finalDict = try CFB0Decoder.decode(body2).dictionaryValue,
              let responseIV = finalDict["iv"]?.bytesValue,
              responseIV.count == 16 else {
            throw ACPEncryptedSessionError.invalidSRPResponse
        }

        // Step 3: Derive AES-128-CTR keys.
        let (requestKey, responseKey) = try AppleSRP.deriveKeys(sessionKey: srp.sessionKey)
        let requestCipher = ACPStreamCipher(key: requestKey, iv: requestIV)
        let responseCipher = ACPStreamCipher(key: responseKey, iv: responseIV)

        func callRPC(function: String, flags: UInt32) async throws {
            let rpcBody = CFB0Encoder.encode(.dictionary([
                "function": .string(function),
                "inputs": .dictionary([
                    "drTY": .dictionary(dirtyPlist),
                    "allowMinimal": .bool(true)
                ])
            ]))
            let rpcPacket = ACPPacket(
                flags: flags,
                command: .rpc,
                headerKey: headerKey,
                body: rpcBody
            )
            let encrypted = try requestCipher.crypt(rpcPacket.encode())
            try await conn.send(encrypted)

            let encRespHeader = try await conn.receiveExact(ACPPacket.headerSize)
            let respHeaderData = try responseCipher.crypt(encRespHeader)
            let respHeader = try ACPPacket.decodeHeader(respHeaderData, validateChecksum: false)
            if respHeader.errorCode == ACPPacket.errWrongPassword {
                throw UserFacingError.invalidPassword()
            }
            if respHeader.errorCode != 0 {
                throw ACPEncryptedSessionError.rpcFailed(function, Int(Int32(bitPattern: respHeader.errorCode)))
            }
            if respHeader.bodySize > 0 {
                let encBody = try await conn.receiveExact(respHeader.bodySize)
                let body = try responseCipher.crypt(encBody)
                if let dict = try CFB0Decoder.decode(body).dictionaryValue,
                   let status = dict["status"]?.uintValue, status != 0 {
                    throw ACPEncryptedSessionError.rpcFailed(function, Int(status))
                }
            }
        }

        // Step 4: Validate with parseDirtyPlist.
        try await callRPC(function: "acpd.parseDirtyPlist", flags: 4)
        if dryRunOnly {
            return
        }
        // Step 5: Apply with setDirtyPlist.
        try await callRPC(function: "acpd.setDirtyPlist", flags: 0)
        #else
        throw ACPEncryptedSessionError.transportUnavailable
        #endif
    }
}

#if canImport(Network)
private final class AsyncTCPConnection: @unchecked Sendable {
    private let connection: NWConnection
    private let queue = DispatchQueue(label: "com.tarmac.acp.encrypted")
    private let timeoutSeconds: TimeInterval
    private let lock = NSLock()
    private var buffer = Data()
    private var closed = false

    init(host: String, port: UInt16, timeoutSeconds: TimeInterval) {
        let endpoint = NWEndpoint.hostPort(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(rawValue: port) ?? 5009
        )
        self.connection = NWConnection(to: endpoint, using: .tcp)
        self.timeoutSeconds = timeoutSeconds
    }

    func connect() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let done = OnceGate()
            queue.asyncAfter(deadline: .now() + timeoutSeconds) {
                if done.enter() {
                    self.close()
                    continuation.resume(throwing: UserFacingError.connectionTimedOut())
                }
            }
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if done.enter() {
                        continuation.resume()
                    }
                case .failed(let err):
                    if done.enter() {
                        self.close()
                        continuation.resume(throwing: err)
                    }
                case .cancelled:
                    if done.enter() {
                        continuation.resume(throwing: UserFacingError.connectionTimedOut())
                    }
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
    }

    func send(_ data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { err in
                if let err {
                    continuation.resume(throwing: err)
                } else {
                    continuation.resume()
                }
            })
        }
    }

    func receiveExact(_ count: Int) async throws -> Data {
        while true {
            let extracted: Data? = lock.withLock {
                if buffer.count >= count {
                    let slice = Data(buffer.prefix(count))
                    buffer = Data(buffer.dropFirst(count))
                    return slice
                }
                return nil
            }
            if let extracted {
                return extracted
            }
            let isClosed = lock.withLock { closed }
            if isClosed {
                throw ACPProtocolError.packetTooShort
            }

            let chunk = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                connection.receive(minimumIncompleteLength: 1, maximumLength: max(65_536, count)) { data, _, isComplete, err in
                    if let data, !data.isEmpty {
                        continuation.resume(returning: data)
                    } else if let err {
                        continuation.resume(throwing: err)
                    } else if isComplete {
                        continuation.resume(throwing: ACPProtocolError.packetTooShort)
                    } else {
                        continuation.resume(returning: Data())
                    }
                }
            }
            if !chunk.isEmpty {
                lock.withLock {
                    buffer.append(chunk)
                }
            }
        }
    }

    func close() {
        lock.withLock {
            closed = true
        }
        connection.cancel()
    }
}

private final class OnceGate: @unchecked Sendable {
    private let lock = NSLock()
    private var triggered = false
    func enter() -> Bool {
        lock.withLock {
            if triggered { return false }
            triggered = true
            return true
        }
    }
}
#endif
