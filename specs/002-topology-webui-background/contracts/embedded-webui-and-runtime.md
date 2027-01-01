# Contracts: Network Layout, Embedded Web UI, Custom TLS, and Background Runtime

**Feature**: `002-topology-webui-background`  
**Date**: 2027-01-01

## 1. Module Dependency Contract

```text
AirPortCore (library)
  ^
  +-- AirPortWebCore (new library: router, auth, TLS config, static assets, HTTPS server)
  |     ^
  |     +-- AirPortExpressApp ("Tarmac" macOS executable, single self-contained binary)
  |     +-- AirPortWebServer (cross-platform CLI executable)
  |     +-- AirPortWebServerTests
  +-- AirPortCLI
  +-- AirPortCoreTests
```

No external helper executable may be launched by `Tarmac`. All Web UI HTTP/HTTPS handling runs in-process inside `Tarmac`.

---

## 2. TLS Certificate Manager Contract (`AirPortWebCore`)

```swift
public struct ValidatedTLSIdentity: Sendable {
    public let subjectSummary: String
    public let expiresAt: Date
    public let isSelfSigned: Bool
    // macOS SecIdentity bridged cleanly for NWProtocolTLS
}

public protocol TLSCertificateManaging: Sendable {
    func loadOrCreateAutomaticIdentity() throws -> ValidatedTLSIdentity
    func validatePEMPair(certificateURL: URL, privateKeyURL: URL) throws -> ValidatedTLSIdentity
    func validatePKCS12(bundleURL: URL, passphrase: SecretValue?) throws -> ValidatedTLSIdentity
}
```

### Error Contract
- Unreadable/missing file -> `UserFacingError` with code `TLS_FILE_MISSING`.
- Malformed PEM or PKCS#12 -> `TLS_INVALID_FORMAT`.
- Wrong PKCS#12 passphrase -> `TLS_INVALID_PASSPHRASE`.
- Mismatched certificate/private key -> `TLS_KEY_MISMATCH`.
- Expired certificate -> `TLS_CERTIFICATE_EXPIRED`.
- Private key bytes and passphrases MUST NEVER appear in any error message or log entry.

---

## 3. Embedded HTTPS Server Contract (`AirPortWebCore`)

```swift
public protocol EmbeddedWebServerControlling: Sendable {
    func start(
        bindHost: String,
        port: UInt16,
        adminPassword: SecretValue,
        tlsProfile: TLSCertificateProfile,
        pkcs12Passphrase: SecretValue?,
        devices: [AirPortBaseStation]
    ) async throws -> URL

    func stop() async
    func updateDevices(_ devices: [AirPortBaseStation]) async
}
```

### Behavior Contract
- Default port: `3232`. Valid range: `1024...65535`.
- Default bind host: `"0.0.0.0"`. Localhost-only toggle uses `"127.0.0.1"`.
- Port already in use (`EADDRINUSE`) throws `UserFacingError` with code `WEBUI_PORT_IN_USE` containing the conflicted port number and guidance to choose another port.
- Missing password throws `UserFacingError` with code `WEBUI_PASSWORD_REQUIRED`.
- Returns the reachable local URL (e.g., `https://<local-ip>:3232` or `https://127.0.0.1:3232`).
- Serves `GET /`, static assets, `POST /api/login`, `POST /api/logout`, and authenticated `/api/*` endpoints through the existing `WebRequestRouter`.

---

## 4. Background Runtime Controller Contract (`AirPortExpressApp`)

- **Single instance**: On launch, detects any existing process with the same bundle ID (`com.tarmac.utility`). If found, posts `DistributedNotificationCenter` notification `com.tarmac.utility.reopenMainWindow` and terminates the new duplicate instance immediately.
- **Reopen handling**: Responds to both `com.tarmac.utility.reopenMainWindow` and `applicationShouldHandleReopen(_:hasVisibleWindows:)` by switching `NSApp.setActivationPolicy(.regular)` and bringing the main window to front without restarting the Web UI.
- **Last window closed**: Returns `false` from `applicationShouldTerminateAfterLastWindowClosed` only when `webUIEnabled && keepRunningInBackground`, then sets `NSApp.setActivationPolicy(.accessory)` to hide the Dock icon.
- **Launch at login**: Calls `SMAppService.mainApp.register()` / `unregister()` only when `webUIEnabled == true`. When `webUIEnabled == false`, calls `unregister()` automatically.
- **Menu bar `NSStatusItem`**: Shown only when `webUIEnabled && showMenuBarIconInBackground` (while running in background). Items (emoji-free):
  1. Status header (`"Web UI: Running on port <port>"` or `"Web UI: Stopped"`)
  2. `Open Tarmac`
  3. `Copy Web UI URL` (enabled when running)
  4. `Open Web UI in Browser` (enabled when running)
  5. `Start Web UI` / `Stop Web UI`
  6. Separator
  7. `Quit Tarmac`

---

## 5. Standalone Network Layout Window Contract (`AirPortExpressApp`)

- Scene: `Window("Network Layout", id: "network-layout")`.
- Trigger: Dedicated "Network Layout" button in the sidebar footer / toolbar and `Cmd+L` menu command.
- Displays:
  - Upstream `"Internet / Upstream Router"` node at top.
  - Discovered `AirPortBaseStation` nodes below with solid link (wired Ethernet) or dashed link (wireless).
  - Status badges (`Online`, `Warning`, `Offline`) without emojis.
  - Clickable node popover with IP, model, firmware, AirPlay speaker name, link type, and `"Open in Main Window"` action.
  - Empty state with `"Refresh"` and `"Configure Other..."` buttons.
