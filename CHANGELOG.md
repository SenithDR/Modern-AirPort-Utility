# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- **Standalone Network Layout Window (`AirPortCore`, `AirPortExpressApp`)**: Added an on-demand visual topology diagram (`Window` scene opened from the sidebar footer or `Cmd+L`) displaying the upstream Internet node, solid Ethernet vs. dashed wireless links, emoji-free status badges, AirPlay speaker names, click popovers with **Open in Main Window**, and empty-state actions.
- **Self-Contained Embedded HTTPS Web UI (`AirPortWebCore`, `AirPortExpressApp`)**: Extracted shared Web UI logic into the `AirPortWebCore` library target so `Tarmac.app` runs a password-protected HTTPS server directly in-process with zero external helper binaries. Defaults to port `3232` on all local interfaces (`0.0.0.0`) with an optional localhost-only (`127.0.0.1`) toggle, live status, copy/open URL actions, and clear `EADDRINUSE` port-conflict reporting.
- **Custom TLS Certificate Selection (`AirPortWebCore`, `AirPortExpressApp`)**: Added a clean-room `CryptoKit` self-signed X.509 v3 certificate generator plus Settings UI pickers for custom PEM certificate/key pairs (`.crt`/`.pem` + `.key`/`.pem`) and PKCS#12 bundles (`.p12`/`.pfx` with optional import passphrase), with cryptographic matching/expiration validation, subject and expiry metadata display, safe error fallback, and one-click revert to automatic.
- **Gated Background Mode, Launch at Login, Single Instance & Menu Bar (`AirPortCore`, `AirPortExpressApp`)**: Added **Background Mode and Startup** settings (strictly gated on the embedded Web UI being enabled) supporting background persistence when the main window closes, `SMAppService.mainApp` login registration, open vs. hidden startup visibility, automatic Dock icon hiding in background mode, single-instance reopen from Spotlight/Applications/Finder, and an optional emoji-free menu bar status item.

## [1.0.2-alpha] - 2027-01-01

### Added
- **About Section in Settings (`AirPortExpressApp`)**: Added an About Tarmac section in `AppPreferencesView` displaying the dynamic version/build number, project summary, and links to the GitHub repository and releases page.
- **Selectable Firmware Versions & Local File Verification (`AirPortCore`, `AirPortExpressApp`)**: Made official catalog rows selectable with Update/Reflash/Downgrade badges, added firmware download and integrity verification, wired the local `.basebinary` file importer, and routed installation through the guarded confirmation flow.
- **Live Operation Progress Banner (`AirPortExpressApp`)**: Added a Liquid Glass progress banner with a spinner and status text while connecting, applying changes, waiting for the base station to finish reloading, or downloading firmware.
- **In-App Settings Section (`AirPortExpressApp`)**: Expanded `AppPreferencesView` into a full settings sheet (accessible from the sidebar gear button and `Cmd+,`) covering auto-connect, background monitoring, enhanced Liquid Glass sidebar, Keychain password clearing, error log inspection/clearing, and Web UI CLI guidance.
- **Enhanced Liquid Glass Sidebar (`AirPortExpressApp`)**: Updated `TopologyView` to render translucent frosted device cards with `Connected` badges, a subtle material backdrop, and a bottom glass toolbar with Configure Other, Settings, and Refresh controls.

### Fixed
- **Notification Banner Overlay Layout (`AirPortExpressApp`)**: Moved status, loading, and error banners into a safe-area-respecting top overlay on the detail view with animations scoped to the overlay so showing or dismissing notifications no longer shifts content or the sidebar behind the titlebar.
- **High-Visibility Notification Banners (`AirPortExpressApp`)**: Upgraded status, loading, and error banners with semantic tinted backgrounds (green for success, accent blue for info/progress, orange for errors), filled icons, crisp borders, subtle drop shadows, medium-weight text, and larger circular dismiss hitboxes.
- **Strict `.basebinary` Firmware Verification (`AirPortCore`, `AirPortExpressApp`)**: Removed permissive local-file fallback validation and enforced Apple `.basebinary` header magic (`APPLE-FIRMWARE\0`), embedded hardware product ID matching, and full-file Adler-32 checksum verification, surfacing verification failures as errors with color-coded pass/fail indicators and restricting the local file picker to `.basebinary` images.
- **Unified Liquid Glass Footer Buttons (`AirPortExpressApp`)**: Added a reusable `DetailFooterButton` matching the Liquid Glass capsule style used in the Summary tab and sidebar footer, and replaced `.glassProminent` action buttons across AirPlay, Base Station, Internet, Wireless, Network, Advanced, and Firmware views.
- **Consistent Bottom Footer Bar & Export Backup Shape (`AirPortExpressApp`)**: Fixed the `Export Backup` menu button shape and duplicate chevron by using `.menuStyle(.button)` with `.menuIndicator(.hidden)`, removed trailing ellipsis from `Restore Defaults`, and introduced a shared `DetailFooterBar` pinned via `.safeAreaInset(edge: .bottom)` across AirPlay, Base Station, Internet, Wireless, Network, Advanced, and Firmware views so every tab aligns with the sidebar footer.
- **Summary Badge & Raw Property Inspector Usability (`AirPortExpressApp`)**: Removed the `Read-Only Session` badge and `(read-only)` connection suffix, renamed the raw inspector to `Raw Configuration Property Inspector`, and replaced the narrow `DisclosureGroup` with a full-row clickable header featuring property count, `Show`/`Hide` indicator, hover highlight, and rotating chevron.
- **Sidebar Default Width & Aligned Maintenance Footer (`AirPortExpressApp`)**: Widened the sidebar column (`min: 260, ideal: 280, max: 340`) and prevented `Configure Other` from wrapping onto two lines, and restyled `MaintenanceActionsView` as a bottom Liquid Glass footer bar aligned horizontally with the sidebar footer buttons (`34pt` height, `10pt` vertical padding).
- **Button Hitboxes, Hover Feedback & Matching Control Scale (`AirPortExpressApp`)**: Expanded sidebar footer and toolbar button hitboxes to cover the full glass capsule/circle, added smooth hover highlights, and scaled icons and control heights to match the native sidebar collapse button.
- **Button Focus Ring, Auto-Dismissing Status Banner & Toolbar Margin (`AirPortExpressApp`)**: Disabled persistent square focus rings on custom glass buttons, added smooth 6-second auto-dismissal for status notifications, and balanced trailing toolbar padding so top and right margins match evenly.
- **Detail Pane Readability & Single Toolbar Border (`AirPortExpressApp`)**: Restored a solid window background on the main detail pane for high text contrast, tuned the behind-window sidebar vibrancy to `.sidebar` material with improved `Connected` badge contrast, and hid the redundant system toolbar background capsule behind the uniform Liquid Glass icon bar.
- **Uniform Top Toolbar Icon Bar (`AirPortExpressApp`)**: Replaced the asymmetric segmented `Picker` in the top toolbar with a uniform custom Liquid Glass icon bar featuring equal-width buttons, symmetrical inner capsule padding on all sides, tooltips, and balanced trailing alignment.
- **Local Firmware File Picker (`AirPortExpressApp`)**: Replaced SwiftUI `.fileImporter` with a native AppKit `NSOpenPanel` in `FirmwareMaintenanceView` supporting `.basebinary` and generic firmware image files reliably.
- **Behind-Window Sidebar Translucency (`AirPortExpressApp`)**: Switched the sidebar backdrop to `NSVisualEffectView` (`blendingMode: .behindWindow`, `material: .hudWindow`) and enabled `.containerBackground(.ultraThinMaterial, for: .window)` so desktop translucency renders cleanly through the sidebar.

## [1.0.1-alpha] - 2027-01-01

### Fixed
- **Post-Apply Device Selection, Auth State & Toolbar Sizing (`AirPortCore`, `AirPortExpressApp`)**: Added non-destructive `AirPortBaseStation.mergeDiscovered` so transient Bonjour drops after applying changes no longer deselect the active device or drop its authenticated session, matched authentication state by device ID, MAC, or host, refreshed the sidebar device entry immediately after saving, and stabilized the toolbar segmented picker width.

## [1.0.0-alpha] - 2027-01-01

### Fixed
- **Encrypted ACP Configuration Writes (`AirPortCore`, `AirPortExpressApp`)**: Implemented clean-room `CFB0Encoder`, pure-Swift `SRPBigUInt` AppleSRP SRP-6a authentication (`0x1A`), PBKDF2-HMAC-SHA1 key derivation, stateful AES-128-CTR framing, and encrypted `acpd.parseDirtyPlist` / `acpd.setDirtyPlist` RPC writes (`0x19`) required by AirPort 7.8.1 firmware, resolving `packetTooShort` failures when saving changes. Filtered write payloads to changed fields only and added graceful post-write read-back retries.
- **Prominent Button Shape Consistency (`AirPortExpressApp`)**: Replaced mixed `.buttonStyle(.borderedProminent)` + `.glassEffect(.regular.interactive(), in: .capsule)` modifiers with native `.buttonStyle(.glassProminent)` so primary action buttons maintain a consistent shape at rest and when pressed.
- **Review Changes Status Feedback (`AirPortExpressApp`)**: Added a dismissible status banner to `MainContentView`, replaced silent returns when unauthenticated with explicit user-facing errors, surfaced clear feedback when no settings have changed, and handled disabling Keychain persistence directly from Base Station settings.
- **Bridge Mode, Time Zone, and IPv6 Extraction (`AirPortCore`)**: Fixed AirPort 7.8.1 Router Mode detection to derive Bridge Mode, DHCP Only, and DHCP and NAT from `Prof` `raNA`/`raDS` flags instead of relying solely on `raTr`, extracted `timz.zoneName` into Base Station time zone, and extracted IPv6 mode from `6cfg`/`6aut`.
- **Readable Review Changes Diff (`AirPortCore`, `AirPortExpressApp`)**: Updated `stageCoreUpdate` and `stageAdvancedUpdate` to emit only genuinely modified fields (eliminating spurious `inDM`/`inDN`/`inV6` diffs), added human-readable field labels and formatted enum/unit values via `ACPPropertyCatalog`, and hid the empty diff list for maintenance actions.
- **Raw Property Inspector Descriptions (`AirPortCore`, `AirPortExpressApp`)**: Added plain-English labels, descriptions, and formatted values for all known ACP property keys in the Advanced Options inspector.
- **Time Zone Picker (`AirPortCore`, `AirPortExpressApp`)**: Replaced the free-text time zone field with a dropdown of known IANA time zones with GMT offsets, defaulting to the host machine's current time zone.
- **AirPort 7.8.1 AirPlay & Profile Decoding (`AirPortCore`, `AirPortExpressApp`)**: Fixed 2-byte `auRR` AirPlay enablement flag decoding and encoding, switched ACP string payloads to non-NUL UTF-8 and 4-byte packed IPv4 codecs, added a clean-room `CFB0Decoder` for `Prof` binary profile containers, normalized AirPort 7.8.1 configuration properties across AirPlay, Base Station, Internet, Wireless, Network, and Advanced views, and forced `AirPlaySettingsView` state refresh when authentication completes.
- **Keychain Credential Persistence & Auto Sign-In (`AirPortCore`, `AirPortExpressApp`)**: Stored opted-in base station passwords under the canonical device MAC identifier alongside a non-sensitive `KnownDeviceStore` host mapping, added automatic background sign-in using saved Keychain credentials on launch and device selection, pre-filled `Configure Other` with remembered credentials, and added legacy Keychain service fallback (`com.airportexpress.utility` -> `com.tarmac.utility`).
- **AirPlay ACP Property Keys (`AirPortCore`)**: Mapped AirPlay configuration read/write operations to the verified AirPort 7.x ACP keys (`auRR` enable, `auNN` speaker name, `auNP` speaker password, `aWan` AirPlay over WAN) so existing AirPlay 2 settings populate immediately after sign-in.
- **Data Slice Crash on Successful ACP Login (`AirPortCore`)**: Fixed a `Foundation.Data` non-zero `startIndex` slice bounds crash in `TCPACPClient.sendACPStream` after stripping the 128-byte `acpp` reply header, and made `ACPWireElement.decodeStream` slice-safe.
- **ACP Password Entry Timeout (`AirPortCore`)**: Replaced placeholder ACP framing with the exact AirPort 7.x 128-byte big-endian `acpp` header layout (`!4s8i12x32s48x`), XOR header keystream, `!4s2I` streamed wire elements, buffered TCP receive handling, single-property-per-connection `setprop` writes, and ad-hoc bundle signing in `Scripts/bundle-macos-app.sh` so `Info.plist` (`NSLocalNetworkUsageDescription`) is bound for macOS Local Network access. Verified live against AirPort Express A1392 (`10.0.1.1:5009`) in 39 ms.
- **Live Firmware Online Catalog (`AirPortCore`, `AirPortExpressApp`)**: Implemented live fetching and parsing of Apple's official `https://apsu.apple.com/version.xml` plist filtered by hardware `productID` (e.g., `115` for `AirPort10,115`) and rendered the loaded catalog releases with `Newest` and `Installed` badges directly in `FirmwareMaintenanceView`.
- **Direct IP Device Merge (`AirPortExpressApp`)**: Merged authenticated direct-IP connections with existing Bonjour-discovered sidebar entries by MAC address or IP so devices update in place without duplicates.

### Added
- **Brand Identity & App Icon (`Tarmac`)**: Renamed the macOS application binary, bundle, window title, menu bar, and Web UI to **Tarmac**, and added a clean-room modern macOS Liquid Glass app icon (`Assets/AppIcon.png`, `Assets/AppIcon.icns`).
- **Shared Core (`AirPortCore`)**:
  - Clean-room Apple Configuration Protocol (ACP) packet framing, Adler-32 checksums, key derivation, typed 4-character property codecs, and TCP port 5009 client over `Network.framework`.
  - Automatic Bonjour/mDNS discovery (`_airport._tcp`, `_airplay._tcp`, `_raop._tcp`), cross-platform discovery adapter, and direct IP connection ("Configure Other").
  - `SafetyGuard` enforcing field-level diff previews, self-lockout detection (e.g., disabling Wi-Fi while connected wirelessly), single-use confirmation tokens, and concurrent-edit conflict detection.
  - Dual-format configuration backups supporting Apple `.baseconfig` (XML plist) and native `.apxconfig` (JSON preserving Advanced Options) with full and selective restore.
  - Isolated firmware verification and flashing service supporting local `.basebinary` files and catalog lookups with model matching and integrity verification.
  - Opt-in OS credential storage (`KeychainCredentialStore` on macOS, cross-platform adapters, and session-only memory fallback).
  - Plain-language `UserFacingError` catalog and error-only `FileErrorLogStore` with mandatory secret redaction and automatic 14-day / 10 MB cleanup.
- **Native macOS Application (`AirPortExpressApp`)**:
  - Apple Silicon (`arm64`) SwiftUI interface using macOS Liquid Glass navigation and control chrome.
  - Device inventory sidebar, topology summary, connected clients view, AirPlay / AirPlay 2 settings (with HomeKit-managed detection), Base Station, Internet, Wireless, Network, model-gated Auxiliary Hardware, isolated Advanced Options, and isolated Firmware Maintenance views.
  - Optional background problem monitoring and macOS Settings window.
- **Cross-Platform Web UI (`AirPortWebServer`) & CLI (`AirPortCLI`)**:
  - Password-protected HTTPS Web UI server with salted password hashing, `HttpOnly; SameSite=Strict` session cookies, brute-force rate limiting (`429`), `--allow-http` opt-in, and embedded emoji-free web console.
  - Headless `AirPortCLI` for `discover` and `status` checks.
- **Build, Tests, and Documentation**:
  - `Scripts/bundle-macos-app.sh` to package `AirPortExpress.app` and verify zero private framework links.
  - Swift Testing suites covering ACP protocol, AirPlay codecs, safety guards, configuration validation, backups, error-only log redaction/pruning, and Web UI security.
  - Project specification, architecture plan, `CONTRIBUTING.md`, `CHANGELOG.md`, and `docs/USER_MANUAL.md` outline.
