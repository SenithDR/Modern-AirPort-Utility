import Foundation

/// Non-sensitive metadata store tracking remembered AirPort device identifiers
/// and their last known reachable IP address or hostname.
/// Passwords and secrets are NEVER stored here; they live exclusively in CredentialStore.
public final class KnownDeviceStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let hostsKey = "com.tarmac.knownHostsByDeviceID"
    private let rememberedKey = "com.tarmac.rememberedDeviceIDs"
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func recordRememberedHost(_ host: String, forDeviceID deviceID: String) {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedID = deviceID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedHost.isEmpty, !trimmedID.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }
        var hosts = (defaults.dictionary(forKey: hostsKey) as? [String: String]) ?? [:]
        hosts[trimmedID] = trimmedHost
        defaults.set(hosts, forKey: hostsKey)

        var remembered = Set(defaults.stringArray(forKey: rememberedKey) ?? [])
        remembered.insert(trimmedID)
        defaults.set(Array(remembered).sorted(), forKey: rememberedKey)
    }

    public func removeRememberedHost(forDeviceID deviceID: String) {
        let trimmedID = deviceID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }
        var hosts = (defaults.dictionary(forKey: hostsKey) as? [String: String]) ?? [:]
        hosts.removeValue(forKey: trimmedID)
        defaults.set(hosts, forKey: hostsKey)

        var remembered = Set(defaults.stringArray(forKey: rememberedKey) ?? [])
        remembered.remove(trimmedID)
        defaults.set(Array(remembered).sorted(), forKey: rememberedKey)
    }

    public func host(forDeviceID deviceID: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        let hosts = (defaults.dictionary(forKey: hostsKey) as? [String: String]) ?? [:]
        return hosts[deviceID]
    }

    public func rememberedDeviceIDs() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return defaults.stringArray(forKey: rememberedKey) ?? []
    }

    public func isRemembered(deviceID: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let remembered = Set(defaults.stringArray(forKey: rememberedKey) ?? [])
        return remembered.contains(deviceID)
    }
}
