# Phase 0 Research: AirPort Express & AirPort Utility Replacement

**Feature**: `001-airport-express-utility` | **Date**: 2027-01-01 | **Branch**: `main`

This document records the resolved technical decisions for building a clean-room, future-proof replacement for Apple's retiring AirPort Utility, prioritizing AirPort Express 2nd Generation (A1392) devices operating as AirPlay 2 audio receivers.

## Live Read-Only Reference Observation

Non-destructive mDNS inspection performed on the local network (`en0`, subnet `10.10.30.0/24`) confirmed the primary target hardware without modifying any device state:

- **AirPort Base Station (`_airport._tcp.local.`)**: `Sky Lounge APE` at `Sky-Lounge-APE.local.:5009`
  - Model identifier: `AirPort10,115` (`syAP=115`, AirPort Express 2nd Generation / A1392)
  - Firmware version: `7.8.1` (`srcv=78100.3`)
  - Hardware flags: `syFl=0x80C`, `raSt=3`, `raNA=0`, `bjSd=5`
- **AirPlay 2 Endpoint (`_airplay._tcp.local.`)**: `Sky Lounge` at `Sky-Lounge-APE.local.:7000`
  - Protocol version: `protovers=1.1`, `srcvers=366.0`, `fv=p20.78100.3`
  - Model: `AirPort10,115`, manufacturer: `Apple Inc.`
- **RAOP Endpoint (`_raop._tcp.local.`)**: `AC7F3EE8ACCB@Sky Lounge`
- **HomeKit (`_hap._tcp.local.`)**: No active pairing advertised during observation

## Technical Decisions

### 1. Unified Language & Package Architecture

- **Decision**: Build a single Swift 6.4 multi-target Swift Package Manager workspace comprising:
  - `AirPortCore` — shared, cross-platform library (models, clean-room ACP client, discovery abstraction, backup codecs, safety guards, credential store protocol, error-only redacted logger).
  - `AirPortExpressApp` — Phase 1 native ARM64 macOS SwiftUI Liquid Glass desktop application.
  - `AirPortWebServer` — Phase 2 cross-platform HTTPS password-protected Web UI service runnable on macOS, Linux, and Windows.
  - `AirPortCLI` — optional headless diagnostic and scripting CLI over `AirPortCore`.
- **Rationale**: Swift 6.4 is installed natively on the Apple Silicon macOS 27.2.1 host with Command Line Tools (`SwiftUI`, `Network`, `Security`, and `CryptoKit` all present in `MacOSX.sdk`), builds and tests cleanly via `swift build` and `swift test` without requiring full Xcode, and compiles natively on macOS, Linux, and Windows so one clean-room protocol implementation serves every surface.
- **Alternatives considered**:
  - *Swift frontend + Python backend hybrid*: Rejected because it duplicates packaging, complicates distribution on macOS and Windows, and increases runtime failure modes.
  - *Electron / Tauri cross-platform shell*: Rejected because it violates Constitution Principles I and III (native Apple Silicon macOS Liquid Glass requirement).

### 2. Clean-Room ACP Protocol Implementation

- **Decision**: Implement the Apple Configuration Protocol (ACP) natively in pure Swift inside `AirPortCore/Protocol/ACP/` over TCP port 5009 (`acpp` binary header framing, session authentication and key-derived encryption, typed 4-character property dictionary get/set, restart, factory-reset, and firmware transfer commands). Author all code clean-room using community interoperability research (`jackhumphries/airport-utility`, `tdsojohn/airport-express-tools`) and non-destructive read-only observation only.
- **Rationale**: Pure Swift removes all dependencies on private Apple frameworks (`Apple80211`, AirPort private frameworks) and Rosetta 2, ensuring long-term operability after Apple retires AirPort Utility.
- **Alternatives considered**:
  - *Wrapping Apple's private frameworks or launching `AirPort Utility.app` helpers*: Rejected as non-future-proof and prohibited by Constitution Principles I and IV.
  - *Shelling out to an external Python tool*: Rejected to avoid external runtime dependencies and keep protocol logic directly unit-testable in Swift.

### 3. Device Discovery & Direct IP Access

- **Decision**: Abstract discovery behind a `DiscoveryProvider` protocol. On macOS, implement `NetworkDiscoveryProvider` using `Network.framework` (`NWBrowser`) to browse `_airport._tcp`, `_airplay._tcp`, and `_raop._tcp` (correlating base stations with their AirPlay 2 speaker endpoints). In Phase 2, provide cross-platform mDNS discovery adapters for Linux and Windows. Always support direct IP/hostname connection ("Configure Other") over TCP 5009 for cross-subnet or non-broadcast targets such as `10.10.30.128`.
- **Rationale**: `Network.framework` is Apple's supported, future-proof public API on macOS, and direct IP fallback guarantees access even when multicast traffic is blocked or across VLANs.
- **Alternatives considered**:
  - *Relying strictly on mDNS discovery*: Rejected because cross-subnet setups (e.g., VLANs) often do not forward multicast.
  - *Using deprecated Bonjour C APIs exclusively on macOS*: Rejected in favor of `Network.framework`.

### 4. Native macOS Liquid Glass UI (Phase 1)

- **Decision**: Build `AirPortExpressApp` in SwiftUI targeting macOS 26+ (verified on macOS 27.2.1 ARM64) using `NavigationSplitView`, `GlassEffectContainer`, and `.glassEffect(.regular.interactive())` strictly on the navigation and control layer (sidebars, floating toolbars, confirmation panels). Keep scrolling configuration forms and diagnostic tables on clean, high-contrast content surfaces. Use SF Symbols only—zero emojis anywhere in labels, badges, alerts, menus, or notifications.
- **Rationale**: Aligns directly with Apple's Liquid Glass guidelines (avoiding stacked glass on scrolling content), delivers an uncluttered, straightforward, professional UI (FR-020), and eliminates legacy macOS chrome.
- **Alternatives considered**:
  - *AppKit-only legacy nib/toolbar layout*: Rejected because it preserves dated aesthetics and adds unnecessary UI maintenance overhead.
  - *Applying Liquid Glass to every form field and table row*: Rejected due to visual clutter, reduced legibility, and poor rendering performance.

### 5. Dual-Format Configuration Backups

- **Decision**: Support two backup formats through a unified `BackupService`:
  - **Interoperability format (`.baseconfig`)**: Bidirectional Apple property-list XML/binary format compatible with Apple AirPort Utility.
  - **Native full-fidelity format (`.apxconfig`)**: Versioned JSON archive storing all standard configuration sections plus Advanced Options (SNMP, remote syslog, status LED mode, radio tuning, Ethernet speed/duplex, static routes) and metadata that `.baseconfig` cannot represent.
- **Rationale**: Honors Clarification Q3—enables seamless migration from existing Apple backups while preventing loss of Advanced Options.
- **Alternatives considered**:
  - *`.baseconfig` only*: Rejected because it cannot preserve custom/advanced settings unsupported by Apple's format.
  - *Native format only*: Rejected because users need import/export interoperability with Apple AirPort Utility.

### 6. Credential Storage

- **Decision**: Define a `CredentialStore` protocol with three implementations:
  - `KeychainCredentialStore` (`Security.framework`) on macOS (opt-in per device).
  - OS-native secret store adapters on Linux (Secret Service) and Windows (Credential Manager) in Phase 2.
  - `InMemoryCredentialStore` as the default session-only fallback when the user chooses not to persist a password.
- **Rationale**: Honors Clarification Q2—supports automatic reconnection and background problem monitoring securely without forcing a separate master password.
- **Alternatives considered**:
  - *Plaintext config file storage*: Rejected as insecure.
  - *Mandatory custom master-password vault*: Rejected as unnecessary friction compared to OS-native credential storage.

### 7. Phase 2 Cross-Platform Password-Protected HTTPS Web UI

- **Decision**: Implement `AirPortWebServer` in Swift reusing `AirPortCore`, exposing a clean REST API and serving an embedded, static, emoji-free HTML/CSS/JS frontend. Security defaults:
  - Local HTTPS enabled by default with auto-generated self-signed or user-supplied TLS certificate and private key.
  - Explicit opt-in `--allow-http` flag for reverse-proxy or localhost-only deployments.
  - Salted password hashing (PBKDF2/Argon2id via standard cryptographic primitives).
  - `HttpOnly; SameSite=Strict; Secure` session cookies with idle timeout and explicit sign-out.
  - Per-IP sliding-window brute-force rate limiting returning `429 Too Many Requests`.
- **Rationale**: Honors Clarifications Q1 and Q4—delivers true cross-platform LAN management from any browser on macOS, Linux, and Windows while protecting credentials in transit.
- **Alternatives considered**:
  - *Plain HTTP by default*: Rejected because Web UI login and base station configuration traffic would traverse the LAN unencrypted.
  - *Separate Node.js/Python backend*: Rejected to avoid duplicating ACP logic and cross-platform packaging.

### 8. Error Handling & Self-Maintaining Backend Error Logging

- **Decision**: Separate presentation from diagnostics via two dedicated components:
  - `UserFacingError` maps every internal failure (socket timeout, wrong password, incompatible model, stale confirmation token, malformed backup) to a concise, plain-language title, explanation, and actionable next step—never exposing stack traces, raw hex codes, or emojis.
  - `ErrorLogStore` appends structured JSONL diagnostic records **exclusively on error events** (zero routine info/success entries), runs a mandatory secret-redaction filter over all keys and values before writing, and performs automatic cleanup at startup and on a periodic timer enforcing both a **14-day retention limit** and a **10 MB total storage cap**.
- **Rationale**: Directly implements FR-021, FR-022, FR-023, and Constitution Principle VI while keeping disk footprint strictly bounded.
- **Alternatives considered**:
  - *Standard verbose logging (info/debug/warn/error)*: Rejected per explicit user requirement to log only errors and minimize disk usage.
  - *Unbounded single log file*: Rejected because repeated network outages could exhaust disk space.

### 9. Firmware Management Safety Isolation

- **Decision**: Place all firmware update and rollback controls inside a dedicated, visually separated "Firmware Maintenance" section—never next to routine AirPlay or Wi-Fi settings. Support both user-supplied local firmware files (`.basebinary`) and optional online lookup of Apple's official firmware catalog. Enforce:
  1. Hardware model compatibility verification (`syAP` / model ID match).
  2. Cryptographic checksum / integrity verification before enabling the flash action.
  3. Prominent bricking/power-loss warning and a backup recommendation.
  4. Single-use confirmation token requiring explicit user acknowledgement before flashing begins.
- **Rationale**: Honors Clarification Q5 and Constitution Principle V—prevents accidental bricking while preserving offline longevity after Apple's infrastructure retires.
- **Alternatives considered**:
  - *Automatic background firmware flashing*: Rejected due to high bricking risk.
  - *Placing firmware buttons in the main Base Station tab*: Rejected because accidental clicks on routine visits carry unacceptable risk.
