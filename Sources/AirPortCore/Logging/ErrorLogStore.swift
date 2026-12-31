import Foundation

public struct ErrorLogEntry: Codable, Sendable, Equatable {
    public let timestamp: Date
    public let operation: String
    public let deviceIdentifier: String?
    public let errorCode: String
    public let userSummary: String
    public let diagnosticDetail: String

    public init(
        timestamp: Date = Date(),
        operation: String,
        deviceIdentifier: String?,
        errorCode: String,
        userSummary: String,
        diagnosticDetail: String
    ) {
        self.timestamp = timestamp
        self.operation = operation
        self.deviceIdentifier = deviceIdentifier
        self.errorCode = errorCode
        self.userSummary = userSummary
        self.diagnosticDetail = diagnosticDetail
    }
}

public struct LogRetentionPolicy: Sendable, Equatable {
    public let maxAgeDays: Int
    public let maxTotalBytes: Int64

    public init(maxAgeDays: Int = 14, maxTotalBytes: Int64 = 10_485_760) {
        self.maxAgeDays = maxAgeDays
        self.maxTotalBytes = maxTotalBytes
    }
}

/// Scrubs known runtime secrets and common sensitive key/value patterns before any log write.
public enum SecretRedactor {
    private static let keyPattern = try! NSRegularExpression(
        pattern: #"(?i)\b(password|passphrase|secret|token|community|syPW|raPW|wiPW|syPR|authorization)\s*([=:]\s*)([^\s,;&\"]+|\"[^\"]*\")"#,
        options: []
    )

    public static func redact(_ text: String, knownSecrets: Set<String> = []) -> String {
        var result = text
        for secret in knownSecrets where !secret.isEmpty {
            result = result.replacingOccurrences(of: secret, with: "[REDACTED]")
        }
        let range = NSRange(result.startIndex..<result.endIndex, in: result)
        result = keyPattern.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: "$1$2[REDACTED]")
        return result
    }
}

public protocol ErrorLogStore: Sendable {
    /// Persists error events ONLY. Implementations MUST redact all secrets before disk write.
    func recordError(
        operation: String,
        deviceIdentifier: String?,
        error: UserFacingError,
        diagnosticDetail: String
    ) async

    /// Enforces retention (default 14 days) and total size cap (default 10 MB).
    func pruneIfNeeded() async

    /// Returns currently retained error log entries (newest last).
    func readEntries() async -> [ErrorLogEntry]
}

/// Actor-backed JSONL error-only log store with mandatory redaction, age pruning, and byte-cap rotation.
public actor FileErrorLogStore: ErrorLogStore {
    public let logFileURL: URL
    public let policy: LogRetentionPolicy
    private let nowProvider: @Sendable () -> Date
    private var knownSecrets: Set<String> = []

    private let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        return enc
    }()

    private let decoder: JSONDecoder = {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return dec
    }()

    public init(
        logFileURL: URL? = nil,
        policy: LogRetentionPolicy = LogRetentionPolicy(),
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        if let logFileURL {
            self.logFileURL = logFileURL
        } else {
            let logsDir = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Logs/AirPortExpress", isDirectory: true)
            self.logFileURL = logsDir.appendingPathComponent("errors.jsonl")
        }
        self.policy = policy
        self.nowProvider = nowProvider
    }

    public func registerSecretForRedaction(_ secret: SecretValue) {
        if !secret.isEmpty {
            knownSecrets.insert(secret.unsafeRawValue)
        }
    }

    public func recordError(
        operation: String,
        deviceIdentifier: String?,
        error: UserFacingError,
        diagnosticDetail: String
    ) async {
        let safeSummary = SecretRedactor.redact(error.userMessage, knownSecrets: knownSecrets)
        let safeDetail = SecretRedactor.redact(diagnosticDetail, knownSecrets: knownSecrets)
        let safeDevice = deviceIdentifier.map { SecretRedactor.redact($0, knownSecrets: knownSecrets) }

        let entry = ErrorLogEntry(
            timestamp: nowProvider(),
            operation: operation,
            deviceIdentifier: safeDevice,
            errorCode: error.code,
            userSummary: safeSummary,
            diagnosticDetail: safeDetail
        )

        do {
            try ensureDirectoryExists()
            var lineData = try encoder.encode(entry)
            lineData.append(0x0A) // newline

            if FileManager.default.fileExists(atPath: logFileURL.path) {
                let handle = try FileHandle(forWritingTo: logFileURL)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: lineData)
            } else {
                try lineData.write(to: logFileURL, options: .atomic)
            }
        } catch {
            // Never crash application flow if disk logging fails.
        }

        await pruneIfNeeded()
    }

    public func pruneIfNeeded() async {
        guard FileManager.default.fileExists(atPath: logFileURL.path) else {
            return
        }
        guard let raw = try? Data(contentsOf: logFileURL) else {
            return
        }
        let cutoff = nowProvider().addingTimeInterval(-Double(policy.maxAgeDays) * 86_400.0)
        var keptLines: [Data] = []

        for line in raw.split(separator: 0x0A) where !line.isEmpty {
            let lineData = Data(line)
            if let entry = try? decoder.decode(ErrorLogEntry.self, from: lineData), entry.timestamp >= cutoff {
                keptLines.append(lineData)
            }
        }

        // Enforce byte-size cap by removing oldest entries first.
        var totalBytes = keptLines.reduce(Int64(0)) { $0 + Int64($1.count + 1) }
        while totalBytes > policy.maxTotalBytes && !keptLines.isEmpty {
            let removed = keptLines.removeFirst()
            totalBytes -= Int64(removed.count + 1)
        }

        var output = Data()
        for line in keptLines {
            output.append(line)
            output.append(0x0A)
        }

        do {
            try output.write(to: logFileURL, options: .atomic)
        } catch {
            // Keep existing file if rewrite fails.
        }
    }

    public func readEntries() async -> [ErrorLogEntry] {
        guard let raw = try? Data(contentsOf: logFileURL) else {
            return []
        }
        return raw.split(separator: 0x0A).compactMap { slice in
            try? decoder.decode(ErrorLogEntry.self, from: Data(slice))
        }
    }

    private func ensureDirectoryExists() throws {
        let dir = logFileURL.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }
}
