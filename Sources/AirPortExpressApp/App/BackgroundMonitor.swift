import Foundation
import AirPortCore

/// Optional background monitor for base station health warnings and offline transitions.
public actor BackgroundMonitor {
    public var isEnabled: Bool
    private var lastStatuses: [String: HealthStatus] = [:]

    public init(isEnabled: Bool = false) {
        self.isEnabled = isEnabled
    }

    public func setEnabled(_ enabled: Bool) {
        self.isEnabled = enabled
    }

    /// Evaluates updated device list and returns any new problem notices to surface to the user.
    public func evaluate(stations: [AirPortBaseStation]) -> [String] {
        guard isEnabled else { return [] }
        var alerts: [String] = []
        for station in stations {
            let previous = lastStatuses[station.id]
            lastStatuses[station.id] = station.healthStatus
            if station.healthStatus != previous {
                switch station.healthStatus {
                case .warning:
                    alerts.append("\(station.name) reports a status notice requiring attention.")
                case .offline:
                    alerts.append("\(station.name) appears to be offline.")
                default:
                    break
                }
            }
        }
        return alerts
    }
}
