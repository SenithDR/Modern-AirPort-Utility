import Foundation
import AirPortCore

public struct WebSession: Sendable, Equatable {
    public let sessionId: String
    public let createdAt: Date
    public var lastActivityAt: Date
    public var expiresAt: Date

    public init(sessionId: String, createdAt: Date, lastActivityAt: Date, expiresAt: Date) {
        self.sessionId = sessionId
        self.createdAt = createdAt
        self.lastActivityAt = lastActivityAt
        self.expiresAt = expiresAt
    }
}

public enum WebAuthError: Error, Sendable, Equatable {
    case invalidPassword
    case rateLimited(retryAfterSeconds: Int)
    case unauthorized
}

public actor WebAuthManager {
    private let salt: Data
    private let expectedPasswordHash: String
    private let sessionIdleSeconds: TimeInterval
    private let maxFailedAttempts: Int
    private let windowSeconds: TimeInterval
    private let lockoutSeconds: TimeInterval
    private let isHTTPS: Bool
    private let nowProvider: @Sendable () -> Date

    private var sessions: [String: WebSession] = [:]
    private var failedAttemptsByIP: [String: (count: Int, windowStart: Date, lockedUntil: Date?)] = [:]

    public init(
        adminPassword: SecretValue,
        isHTTPS: Bool = true,
        sessionIdleSeconds: TimeInterval = 1800,
        maxFailedAttempts: Int = 5,
        windowSeconds: TimeInterval = 300,
        lockoutSeconds: TimeInterval = 300,
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        let generatedSalt = Data(UUID().uuidString.utf8)
        self.salt = generatedSalt
        self.expectedPasswordHash = Self.hashPassword(adminPassword.unsafeRawValue, salt: generatedSalt)
        self.isHTTPS = isHTTPS
        self.sessionIdleSeconds = sessionIdleSeconds
        self.maxFailedAttempts = maxFailedAttempts
        self.windowSeconds = windowSeconds
        self.lockoutSeconds = lockoutSeconds
        self.nowProvider = nowProvider
    }

    public func login(password: String, clientIP: String) throws -> (session: WebSession, setCookieHeader: String) {
        let now = nowProvider()
        if let state = failedAttemptsByIP[clientIP] {
            if let lockedUntil = state.lockedUntil, lockedUntil > now {
                let remaining = max(1, Int(lockedUntil.timeIntervalSince(now)))
                throw WebAuthError.rateLimited(retryAfterSeconds: remaining)
            }
        }

        let candidateHash = Self.hashPassword(password, salt: salt)
        guard Self.constantTimeEqual(candidateHash, expectedPasswordHash) else {
            recordFailure(for: clientIP, now: now)
            throw WebAuthError.invalidPassword
        }

        failedAttemptsByIP.removeValue(forKey: clientIP)
        let sessionId = UUID().uuidString.replacingOccurrences(of: "-", with: "") + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let session = WebSession(
            sessionId: sessionId,
            createdAt: now,
            lastActivityAt: now,
            expiresAt: now.addingTimeInterval(sessionIdleSeconds)
        )
        sessions[sessionId] = session
        return (session, cookieHeader(value: sessionId, maxAge: Int(sessionIdleSeconds)))
    }

    public func validate(sessionId: String?) -> WebSession? {
        guard let sessionId, var session = sessions[sessionId] else { return nil }
        let now = nowProvider()
        guard session.expiresAt > now else {
            sessions.removeValue(forKey: sessionId)
            return nil
        }
        session.lastActivityAt = now
        session.expiresAt = now.addingTimeInterval(sessionIdleSeconds)
        sessions[sessionId] = session
        return session
    }

    public func logout(sessionId: String?) -> String {
        if let sessionId {
            sessions.removeValue(forKey: sessionId)
        }
        return cookieHeader(value: "", maxAge: 0)
    }

    private func recordFailure(for clientIP: String, now: Date) {
        if var state = failedAttemptsByIP[clientIP], now.timeIntervalSince(state.windowStart) <= windowSeconds {
            state.count += 1
            if state.count >= maxFailedAttempts {
                state.lockedUntil = now.addingTimeInterval(lockoutSeconds)
            }
            failedAttemptsByIP[clientIP] = state
        } else {
            failedAttemptsByIP[clientIP] = (count: 1, windowStart: now, lockedUntil: maxFailedAttempts <= 1 ? now.addingTimeInterval(lockoutSeconds) : nil)
        }
    }

    private func cookieHeader(value: String, maxAge: Int) -> String {
        let secureFlag = isHTTPS ? "; Secure" : ""
        return "apx_session=\(value); Path=/; HttpOnly; SameSite=Strict; Max-Age=\(maxAge)\(secureFlag)"
    }

    private static func hashPassword(_ password: String, salt: Data) -> String {
        var data = Data(password.utf8)
        data.append(salt)
        // Iterative stretching over SHA-256
        var digest = ACPCrypto.sha256Data(data)
        for _ in 0..<1000 {
            var next = digest
            next.append(salt)
            digest = ACPCrypto.sha256Data(next)
        }
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func constantTimeEqual(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs.utf8)
        let b = Array(rhs.utf8)
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<a.count {
            diff |= a[i] ^ b[i]
        }
        return diff == 0
    }
}
