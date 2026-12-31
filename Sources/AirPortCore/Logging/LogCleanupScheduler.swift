import Foundation

/// Runs ErrorLogStore.pruneIfNeeded() at startup and on a periodic interval so logs remain bounded.
public actor LogCleanupScheduler {
    private let logStore: ErrorLogStore
    private let intervalSeconds: TimeInterval
    private var task: Task<Void, Never>?

    public init(logStore: ErrorLogStore, intervalSeconds: TimeInterval = 3600) {
        self.logStore = logStore
        self.intervalSeconds = intervalSeconds
    }

    public func start() {
        guard task == nil else { return }
        let store = logStore
        let interval = intervalSeconds
        task = Task {
            await store.pruneIfNeeded()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                if Task.isCancelled { break }
                await store.pruneIfNeeded()
            }
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
    }
}
