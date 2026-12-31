# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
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
