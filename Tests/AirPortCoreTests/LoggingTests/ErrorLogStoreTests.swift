import Foundation
import Testing
@testable import AirPortCore

@Suite("ErrorLogStore Tests")
struct ErrorLogStoreTests {
    private func makeTempLogURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("airport-log-test-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("errors.jsonl")
    }

    @Test("No entries written without errors")
    func noEntriesWrittenWithoutErrors() async {
        let url = makeTempLogURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileErrorLogStore(logFileURL: url)
        let entries = await store.readEntries()
        #expect(entries.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test("Secrets are redacted before writing errors to disk")
    func secretRedactionOnRecordError() async {
        let url = makeTempLogURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileErrorLogStore(logFileURL: url)
        let secret = SecretValue("SuperSecretWifi123!")
        await store.registerSecretForRedaction(secret)

        await store.recordError(
            operation: "acp.connect",
            deviceIdentifier: "airplay-a1392",
            error: .invalidPassword(),
            diagnosticDetail: "Failed with password=InlinePassword99 and secret=SuperSecretWifi123! community:mycomm"
        )

        let rawText = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        #expect(!rawText.contains("SuperSecretWifi123!"))
        #expect(!rawText.contains("InlinePassword99"))
        #expect(!rawText.contains("mycomm"))
        #expect(rawText.contains("[REDACTED]"))
    }

    @Test("Old entries and excess bytes are pruned automatically")
    func ageAndSizeCapPruning() async {
        let url = makeTempLogURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let oldDate = Date(timeIntervalSince1970: 1_700_000_000)
        let oldStore = FileErrorLogStore(
            logFileURL: url,
            policy: LogRetentionPolicy(maxAgeDays: 14, maxTotalBytes: 10_485_760),
            nowProvider: { oldDate }
        )
        await oldStore.recordError(
            operation: "acp.old",
            deviceIdentifier: "dev-1",
            error: .connectionTimedOut(),
            diagnosticDetail: "Old timeout"
        )

        let currentDate = oldDate.addingTimeInterval(20 * 86_400)
        let currentStore = FileErrorLogStore(
            logFileURL: url,
            policy: LogRetentionPolicy(maxAgeDays: 14, maxTotalBytes: 500),
            nowProvider: { currentDate }
        )
        await currentStore.pruneIfNeeded()
        var entries = await currentStore.readEntries()
        #expect(entries.isEmpty)

        for idx in 0..<6 {
            await currentStore.recordError(
                operation: "acp.burst.\(idx)",
                deviceIdentifier: "dev-\(idx)",
                error: .deviceUnreachable(host: "10.10.30.128"),
                diagnosticDetail: String(repeating: "x", count: 80)
            )
        }
        entries = await currentStore.readEntries()
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let fileSize = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        #expect(fileSize <= 500)
        #expect(!entries.isEmpty)
    }
}
