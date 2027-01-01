import AppKit
import Foundation
import ServiceManagement
import AirPortCore

@MainActor
public final class BackgroundRuntimeController: NSObject, NSApplicationDelegate {
    public static weak var shared: BackgroundRuntimeController?
    private static let reopenNotificationName = Notification.Name("com.tarmac.utility.reopenMainWindow")

    public weak var viewModel: AppViewModel?
    public var openMainWindowAction: (() -> Void)?

    private var statusItem: NSStatusItem?
    private var didEnforceInitialHiddenLaunch = false

    public override init() {
        super.init()
        Self.shared = self
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Enforce single running instance per user session (FR-021).
        if let bundleID = Bundle.main.bundleIdentifier {
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != currentPID }
            if !others.isEmpty {
                DistributedNotificationCenter.default().postNotificationName(
                    Self.reopenNotificationName,
                    object: nil,
                    userInfo: nil,
                    deliverImmediately: true
                )
                others.first?.activate()
                NSApp.terminate(nil)
                return
            }
        }

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleReopenNotification),
            name: Self.reopenNotificationName,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowWillClose),
            name: NSWindow.willCloseNotification,
            object: nil
        )

        DispatchQueue.main.async { [weak self] in
            self?.syncRuntimeState()
        }
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        guard let vm = viewModel else { return true }
        return !vm.backgroundSettings.isBackgroundModeActive(webUIEnabled: vm.webUIEnabled)
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    @objc private func handleReopenNotification() {
        Task { @MainActor in
            self.showMainWindow()
        }
    }

    @objc private func handleWindowWillClose(_ notification: Notification) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)
            self.updateActivationPolicyForCurrentWindows()
        }
    }

    public func applyInitialLaunchVisibilityIfNeeded() {
        guard !didEnforceInitialHiddenLaunch, let vm = viewModel else { return }
        didEnforceInitialHiddenLaunch = true
        if vm.backgroundSettings.shouldLaunchHidden(webUIEnabled: vm.webUIEnabled) {
            for window in NSApp.windows where window.canBecomeMain {
                window.orderOut(nil)
            }
            NSApp.setActivationPolicy(.accessory)
            syncStatusItem()
        }
    }

    public func showMainWindow() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let existing = NSApp.windows.first(where: { $0.canBecomeMain && $0.title == "Tarmac" }) {
            existing.makeKeyAndOrderFront(nil)
        } else {
            openMainWindowAction?()
        }
        syncStatusItem()
    }

    public func updateActivationPolicyForCurrentWindows() {
        guard let vm = viewModel else { return }
        let hasVisibleWindow = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
        if !hasVisibleWindow && vm.backgroundSettings.isBackgroundModeActive(webUIEnabled: vm.webUIEnabled) {
            // Per Q4 Option B: always hide Dock icon while running in background with no open windows.
            NSApp.setActivationPolicy(.accessory)
        } else {
            NSApp.setActivationPolicy(.regular)
        }
        syncStatusItem()
    }

    public func syncRuntimeState() {
        syncStatusItem()
        updateActivationPolicyForCurrentWindows()
    }

    public func syncLoginItemRegistration(enabled: Bool) -> String? {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                    if SMAppService.mainApp.status == .requiresApproval {
                        return "Approval required in System Settings > General > Login Items."
                    }
                    return "Tarmac will start automatically when you log in."
                } else {
                    if SMAppService.mainApp.status == .enabled || SMAppService.mainApp.status == .requiresApproval {
                        try SMAppService.mainApp.unregister()
                    }
                    return nil
                }
            } catch {
                return "Unable to update login item registration. Check System Settings > General > Login Items."
            }
        }
        return nil
    }

    public func syncStatusItem() {
        guard let vm = viewModel else {
            removeStatusItem()
            return
        }
        guard vm.backgroundSettings.shouldShowMenuBarIcon(webUIEnabled: vm.webUIEnabled) else {
            removeStatusItem()
            return
        }

        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            if let button = item.button {
                button.image = Self.makeTarmacMenuBarIcon()
                button.toolTip = "Tarmac"
            }
            statusItem = item
        }

        let menu = NSMenu()
        let statusLine = vm.webUIRunningURL != nil
            ? "Web UI: Running on port \(vm.webUIPort)"
            : "Web UI: Stopped"
        let statusMenuItem = NSMenuItem(title: statusLine, action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)

        menu.addItem(.separator())

        let openItem = NSMenuItem(title: "Open Tarmac", action: #selector(menuOpenTarmac), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let copyItem = NSMenuItem(title: "Copy Web UI URL", action: #selector(menuCopyWebURL), keyEquivalent: "")
        copyItem.target = self
        copyItem.isEnabled = vm.webUIRunningURL != nil
        menu.addItem(copyItem)

        let browserItem = NSMenuItem(title: "Open Web UI in Browser", action: #selector(menuOpenWebBrowser), keyEquivalent: "")
        browserItem.target = self
        browserItem.isEnabled = vm.webUIRunningURL != nil
        menu.addItem(browserItem)

        let toggleTitle = vm.webUIRunningURL != nil ? "Stop Web UI" : "Start Web UI"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(menuToggleWebUI), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Tarmac", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    private func removeStatusItem() {
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    /// Vector template silhouette matching the Tarmac app icon: AirPort Express base station with Wi-Fi arcs above.
    private static func makeTarmacMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            // Base station rounded body (bottom)
            let bodyRect = NSRect(x: 2.0, y: 2.0, width: 14.0, height: 5.5)
            let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: 2.2, yRadius: 2.2)
            bodyPath.fill()

            // Punch out a tiny status LED indicator dot on the front face
            NSGraphicsContext.current?.compositingOperation = .clear
            let ledPath = NSBezierPath(ovalIn: NSRect(x: 8.15, y: 3.9, width: 1.7, height: 1.7))
            ledPath.fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver

            // Inner Wi-Fi arc
            let innerArc = NSBezierPath()
            innerArc.lineWidth = 1.6
            innerArc.lineCapStyle = .round
            innerArc.appendArc(withCenter: NSPoint(x: 9.0, y: 8.6), radius: 3.4, startAngle: 42, endAngle: 138, clockwise: false)
            innerArc.stroke()

            // Outer Wi-Fi arc
            let outerArc = NSBezierPath()
            outerArc.lineWidth = 1.6
            outerArc.lineCapStyle = .round
            outerArc.appendArc(withCenter: NSPoint(x: 9.0, y: 8.6), radius: 6.8, startAngle: 42, endAngle: 138, clockwise: false)
            outerArc.stroke()

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Tarmac"
        return image
    }

    @objc private func menuOpenTarmac() {
        showMainWindow()
    }

    @objc private func menuCopyWebURL() {
        guard let url = viewModel?.webUIRunningURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }

    @objc private func menuOpenWebBrowser() {
        guard let url = viewModel?.webUIRunningURL else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func menuToggleWebUI() {
        guard let vm = viewModel else { return }
        Task {
            if vm.webUIRunningURL != nil {
                await vm.stopEmbeddedWebUI()
            } else {
                await vm.startEmbeddedWebUI()
            }
            self.syncStatusItem()
        }
    }

    @objc private func menuQuit() {
        Task {
            await viewModel?.stopEmbeddedWebUI()
            NSApp.terminate(nil)
        }
    }
}
