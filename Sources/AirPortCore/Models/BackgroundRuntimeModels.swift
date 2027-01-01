import Foundation

public enum StartupWindowVisibility: String, Sendable, Codable, CaseIterable {
    case openWindow
    case hiddenInBackground

    public var displayName: String {
        switch self {
        case .openWindow: return "Open main window"
        case .hiddenInBackground: return "Start hidden in background"
        }
    }
}

/// Persisted preferences governing background execution, login auto-start, and menu bar icon visibility.
/// Per FR-023, background persistence and launch-at-login are strictly gated on the embedded Web UI being enabled.
public struct BackgroundRuntimeSettings: Sendable, Equatable, Codable {
    public var keepRunningInBackground: Bool
    public var launchAtLogin: Bool
    public var startupVisibility: StartupWindowVisibility
    public var showMenuBarIconInBackground: Bool

    public init(
        keepRunningInBackground: Bool = false,
        launchAtLogin: Bool = false,
        startupVisibility: StartupWindowVisibility = .openWindow,
        showMenuBarIconInBackground: Bool = true
    ) {
        self.keepRunningInBackground = keepRunningInBackground
        self.launchAtLogin = launchAtLogin
        self.startupVisibility = startupVisibility
        self.showMenuBarIconInBackground = showMenuBarIconInBackground
    }

    public func isBackgroundModeActive(webUIEnabled: Bool) -> Bool {
        webUIEnabled && keepRunningInBackground
    }

    public func shouldShowMenuBarIcon(webUIEnabled: Bool) -> Bool {
        webUIEnabled && keepRunningInBackground && showMenuBarIconInBackground
    }

    public func shouldLaunchHidden(webUIEnabled: Bool) -> Bool {
        webUIEnabled && launchAtLogin && startupVisibility == .hiddenInBackground
    }

    /// Enforces the FR-023 gating invariant: disabling the embedded Web UI disables background persistence and login auto-start.
    public mutating func applyWebUIGating(webUIEnabled: Bool) {
        if !webUIEnabled {
            keepRunningInBackground = false
            launchAtLogin = false
        }
    }
}
