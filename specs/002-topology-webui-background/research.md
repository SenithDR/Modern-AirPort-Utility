# Research: Visual Network Layout, Embedded Web UI, Custom TLS Certificates, and Background Mode

**Feature**: `002-topology-webui-background`  
**Date**: 2027-01-01

## Decision 1: Self-Contained Web UI Embedding via `AirPortWebCore` Library Target

- **Decision**: Extract the reusable Web UI server, router, authentication manager, TLS configuration, and static web assets from `Sources/AirPortWebServer` into a new Swift Package Manager library target named `AirPortWebCore`. Both `AirPortExpressApp` (the `Tarmac` macOS app executable) and `AirPortWebServer` (the standalone CLI executable) depend on `AirPortWebCore`.
- **Rationale**: Keeps `Tarmac.app` a single self-contained ARM64 binary with zero sidecar executables or shell calls, while preserving the cross-platform `AirPortWebServer` CLI and reusing all existing auth, rate-limiting, CSRF/cookie, and route tests without duplicating code.
- **Alternatives considered**:
  - Bundling `AirPortWebServer` as a separate helper binary inside `Contents/Helpers/`: rejected because it violates the single self-contained binary requirement and complicates ad-hoc signing, lifecycle cleanup, and live device synchronization.
  - Duplicating HTTP routing code inside `AirPortExpressApp`: rejected because it creates drift between macOS and Linux/Windows Web UI behavior.

## Decision 2: Embedded HTTPS Server over `Network.framework` (`NWListener` + `NWProtocolTLS`)

- **Decision**: Implement `EmbeddedHTTPSServer` using public `Network.framework` APIs (`NWListener`, `NWConnection`, `NWProtocolTCP.Options`, and `NWProtocolTLS.Options` configured via `sec_protocol_options_set_local_identity`). Incoming HTTP/1.1 requests are parsed into `WebHTTPRequest`, dispatched to `WebRequestRouter`, and serialized back as HTTP/1.1 responses with `Content-Length` and `Connection: close`. Default port is `3232`, binding to `0.0.0.0` (all local interfaces) by default with an optional Settings toggle for `127.0.0.1` (localhost only). Port conflicts (`POSIXErrorCode.EADDRINUSE` / `NWError.posix(.EADDRINUSE)`) are mapped directly to a plain-language `UserFacingError`.
- **Rationale**: Zero third-party dependencies, native macOS TLS stack, clean cancellation on Stop/Quit, direct in-memory access to live discovered devices, and full compliance with Constitution Principle I (public Apple SDKs only).
- **Alternatives considered**:
  - Adding SwiftNIO + `swift-nio-ssl` dependencies: rejected because it adds heavy external build dependencies and OpenSSL/BoringSSL C libraries when `Network.framework` already provides TLS natively on macOS 26+.
  - Spawning a Python or Node HTTP server: rejected because it is not self-contained and introduces external runtime dependencies.

## Decision 3: Automatic Self-Signed & Custom TLS Certificates (PEM + PKCS#12) via `Security.framework` + `CryptoKit`

- **Decision**:
  - **Custom PKCS#12 (`.p12` / `.pfx`)**: Load and validate using `SecPKCS12Import` with an optional import passphrase (never logged), extract the `SecIdentity`, `SecCertificate`, and `SecKey`, verify expiration (`kSecOIDX509V1ValidityNotAfter`), and read the subject summary (`SecCertificateCopySubjectSummary`).
  - **Custom PEM Pair (`.crt`/`.pem`/`.cer` + `.key`/`.pem`)**: Strip PEM headers and Base64-decode certificate DER and private key DER. Construct `SecCertificate` via `SecCertificateCreateWithData` and `SecKey` via `SecKeyCreateWithData` (detecting RSA and EC keys), verify that the certificate's public key (`SecCertificateCopyKey`) matches the private key's public key (`SecKeyCopyPublicKey`), verify expiration, and construct a `SecIdentity` in memory via `SecIdentityCreate` or a temporary keychain-free import flow (or package into an ephemeral PKCS#12 / user-app-keychain identity keyed to `com.tarmac.utility.webui.tls` with proper cleanup on revert).
  - **Automatic Self-Signed Certificate**: Generate a clean-room X.509 v3 DER certificate in pure Swift using `CryptoKit` (`P256.Signing.PrivateKey`), valid for 397 days with CN `"Tarmac Local Web UI"` and Subject Alternative Names for `localhost`, `127.0.0.1`, and the Mac's local hostname/LAN IP, then store/load its `SecIdentity` from the macOS Keychain (under `com.tarmac.utility.webui.tls`) so browsers do not see a brand-new fingerprint on every restart.
- **Rationale**: Pure public Apple frameworks (`Security.framework` + `CryptoKit`), no `openssl` subprocess required, instant validation with rich user-friendly errors (malformed, expired, wrong passphrase, key mismatch, missing file), and zero private key contents logged.
- **Alternatives considered**:
  - Shelling out to `/usr/bin/openssl`: rejected because external tool behavior varies across OS versions and risks leaking metadata or temp files.
  - Self-signed only without custom certificates: rejected because users explicitly requested custom TLS certificate selection in the UI.

## Decision 4: Standalone On-Demand Network Layout Window

- **Decision**: Declare a second SwiftUI `Window("Network Layout", id: "network-layout")` scene in `AirPortExpressApp` opened via `@Environment(\.openWindow)` from a dedicated toolbar/sidebar "Network Layout" button and keyboard shortcut `Cmd+L`. The window renders a clean, emoji-free Liquid Glass topology canvas: an upstream Internet/router node at the top, connected to each discovered `AirPortBaseStation` node using solid lines for wired Ethernet and dashed lines for wireless links, with colored status badges (`Online`, `Warning`, `Offline`), device name, model label, and AirPlay speaker name. Clicking a node shows a concise popover with IP, firmware, link type, AirPlay status, and an "Open in Main Window" button that selects the device and focuses the main window.
- **Rationale**: Directly matches the clarified requirement (Option C: standalone window that stays open alongside the main window) while keeping the default sidebar list uncluttered.
- **Alternatives considered**:
  - Replacing the detail pane with the topology view: rejected per user clarification (Option C).
  - Modal sheet: rejected because it prevents viewing the map side-by-side with device settings.

## Decision 5: Background Process, Launch at Login, Single Instance, and Menu Bar Icon (Gated on Web UI)

- **Decision**: Implement `BackgroundRuntimeController` (`@MainActor`, `NSObject`, `NSApplicationDelegate`) wired via `@NSApplicationDelegateAdaptor`:
  - **Web UI Gating (`FR-023`)**: Background mode, launch-at-login, startup window visibility, and menu bar icon toggle are enabled ONLY when `webUIEnabled == true`. Turning `webUIEnabled` off immediately disables background persistence, removes the menu bar status item, restores normal Dock visibility if a window is open, and calls `SMAppService.mainApp.unregister()`.
  - **Launch at Login**: Use `SMAppService.mainApp.register()` / `unregister()` and surface clear feedback when `SMAppService.mainApp.status == .requiresApproval`.
  - **Window Close Behavior**: In `applicationShouldTerminateAfterLastWindowClosed(_:)`, return `false` only when `webUIEnabled && keepRunningInBackground`. When the last window closes in background mode, call `NSApp.setActivationPolicy(.accessory)` so the Dock icon is ALWAYS hidden while running in the background (per Q4 Option B).
  - **Launch Visibility**: When launched at login with `launchVisibility == .hiddenInBackground` (and `webUIEnabled == true`), close/order-out the main window on startup and transition to `.accessory` policy while starting the embedded Web UI silently.
  - **Menu Bar Icon**: Manage an `NSStatusItem` displaying a clean SF Symbol (`airplayaudio` or `wifi.router` template image, zero emojis) when `webUIEnabled && showMenuBarIconInBackground && isRunningInBackground` (or while background mode is active). Its menu provides: Open Tarmac, Web UI status line, Copy Web UI URL, Open Web UI in Browser, Start/Stop Web UI, and Quit Tarmac.
  - **Single Instance & Reopen**: On launch, check `NSRunningApplication.runningApplications(withBundleIdentifier:)` for an already running instance with a different PID. If found, post a `DistributedNotificationCenter` notification (`com.tarmac.utility.reopenMainWindow`), activate the existing instance, and terminate the duplicate immediately. The running instance listens for both that notification and `applicationShouldHandleReopen(_:hasVisibleWindows:)`, switches `NSApp.setActivationPolicy(.regular)`, opens/focuses the main window, and preserves the active Web UI server.
- **Rationale**: Uses standard public macOS AppKit and `ServiceManagement` APIs, guarantees a single running instance even when launched from Spotlight while hidden with no Dock or menu bar icon, and avoids useless background residency when the Web UI is disabled.
- **Alternatives considered**:
  - `launchd` user agent plist: rejected because `SMAppService.mainApp` is the modern, signed, System Settings-visible macOS login item API.
  - Leaving the Dock icon visible when running in the background: rejected per user clarification (Option B).
