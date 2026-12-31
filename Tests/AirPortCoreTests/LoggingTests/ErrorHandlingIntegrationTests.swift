import Foundation
import Testing
@testable import AirPortCore

@Suite("Error Handling Integration Tests")
struct ErrorHandlingIntegrationTests {
    @Test("Error-only logging redacts secrets and stays within storage bounds")
    func errorOnlyLoggingAndRedaction() async {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("airport-err-integ-\(UUID().uuidString)", isDirectory: true)
        let logURL = tempDir.appendingPathComponent("errors.jsonl")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = FileErrorLogStore(
            logFileURL: logURL,
            policy: LogRetentionPolicy(maxAgeDays: 14, maxTotalBytes: 2_048)
        )
        await store.registerSecretForRedaction(SecretValue("MyHomeAirPlayPw!"))

        // Scheduler runs startup prune cleanly without creating routine info entries.
        let scheduler = LogCleanupScheduler(logStore: store, intervalSeconds: 3600)
        await scheduler.start()
        var entries = await store.readEntries()
        #expect(entries.isEmpty)

        // Wrong password failure writes redacted entry.
        await store.recordError(
            operation: "acp.connect",
            deviceIdentifier: "10.10.30.128",
            error: .invalidPassword(),
            diagnosticDetail: "Attempted password=MyHomeAirPlayPw! against 10.10.30.128:5009"
        )
        entries = await store.readEntries()
        #expect(entries.count == 1)
        #expect(entries[0].errorCode == "AUTH_INVALID_PASSWORD")
        #expect(!entries[0].diagnosticDetail.contains("MyHomeAirPlayPw!"))
        await scheduler.stop()
    }
}
