import Foundation
import Testing
@testable import AirPortCore

@Suite("Background Runtime Settings Tests")
struct BackgroundRuntimeSettingsTests {
    @Test("Defaults keep background mode and login auto-start off")
    func defaults() {
        let settings = BackgroundRuntimeSettings()
        #expect(settings.keepRunningInBackground == false)
        #expect(settings.launchAtLogin == false)
        #expect(settings.startupVisibility == .openWindow)
        #expect(settings.showMenuBarIconInBackground == true)
        #expect(settings.isBackgroundModeActive(webUIEnabled: false) == false)
        #expect(settings.shouldShowMenuBarIcon(webUIEnabled: false) == false)
        #expect(settings.shouldLaunchHidden(webUIEnabled: false) == false)
    }

    @Test("FR-023: disabling Web UI clears background persistence and login auto-start")
    func gatingOnWebUI() {
        var settings = BackgroundRuntimeSettings(
            keepRunningInBackground: true,
            launchAtLogin: true,
            startupVisibility: .hiddenInBackground,
            showMenuBarIconInBackground: true
        )

        #expect(settings.isBackgroundModeActive(webUIEnabled: true) == true)
        #expect(settings.shouldShowMenuBarIcon(webUIEnabled: true) == true)
        #expect(settings.shouldLaunchHidden(webUIEnabled: true) == true)

        #expect(settings.isBackgroundModeActive(webUIEnabled: false) == false)
        #expect(settings.shouldShowMenuBarIcon(webUIEnabled: false) == false)
        #expect(settings.shouldLaunchHidden(webUIEnabled: false) == false)

        settings.applyWebUIGating(webUIEnabled: false)
        #expect(settings.keepRunningInBackground == false)
        #expect(settings.launchAtLogin == false)
        #expect(settings.showMenuBarIconInBackground == true)
    }
}
