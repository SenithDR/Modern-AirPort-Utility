# Implementation Plan: AirPort Express & AirPort Utility Replacement

**Branch**: `main` (`001-airport-express-utility`) | **Date**: 2027-01-01 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/001-airport-express-utility/spec.md`

## Summary

Build a clean-room, future-proof replacement for Apple's retiring AirPort Utility using a unified **Swift 6.4** multi-target package architecture:

- **Phase 1 (Primary Serviceable Release)**: Shared cross-platform `AirPortCore` library plus `AirPortExpressApp`, a native Apple Silicon (ARM64) macOS desktop application styled with the modern macOS **Liquid Glass** design language. Prioritizes AirPort Express 2nd Generation (A1392) discovery, direct IP access ("Configure Other"), read-only inspection, AirPlay 2 configuration, core Base Station/Internet/Wireless/Network configuration, dual-format backups (`.baseconfig` and `.apxconfig`), isolated Firmware Maintenance with safety warnings, and power-user Advanced Options.
- **Phase 2 (Cross-Platform Network Access)**: `AirPortWebServer`, a cross-platform password-protected **HTTPS Web UI** service sharing `AirPortCore`, enabling authorized browser-based management from macOS, Linux, and Windows over the local network (with explicit opt-in HTTP mode for reverse-proxy or localhost-only deployments).

Every surface enforces a straightforward, uncluttered, strictly professional, zero-emoji UI with plain-language frontend error messages and detailed, secret-redacted, error-only backend logging that automatically rotates and cleans itself up (14-day retention, 10 MB cap).

## Technical Context

**Language/Version**: Swift 6.4 (primary host toolchain verified: `arm64-apple-macosx27.2.0` on macOS 27.2.1; cross-platform Swift package targets for Linux and Windows in Phase 2)

**Primary Dependencies**:
- macOS Phase 1: Public Apple SDK frameworks only — `SwiftUI`, `Network`, `Security`, `CryptoKit`, `Foundation`
- Phase 2 Web Server: Swift standard networking/TLS + embedded static HTML/CSS/JS frontend (no heavy frontend framework required)
- Zero private Apple frameworks; zero proprietary third-party SDKs

**Storage**:
- OS native secure credential store (`Security.framework` Keychain on macOS; Secret Service / Credential Manager adapters on Linux/Windows in Phase 2; opt-in per device, session-only in memory otherwise)
- Portable configuration backups: `.baseconfig` (Apple property-list interoperability) and `.apxconfig` (native JSON full-fidelity archive preserving Advanced Options)
- Backend error-only logs: Local JSONL files with mandatory secret redaction, rotated and pruned automatically (14-day max age, 10 MB max total size)

**Testing**: Swift Testing / XCTest with sanitized deterministic ACP binary fixtures, safety-guard tests, backup round-trip tests, redaction/log-retention tests, and Web API auth/rate-limit integration tests

**Target Platform**:
- Phase 1: macOS 26+ / 27+ on Apple Silicon (`arm64`)
- Phase 2: macOS, Linux, and Windows (server + modern browser Web UI)

**Project Type**: Multi-target desktop application + shared protocol core library + optional cross-platform HTTPS Web UI server + optional diagnostic CLI

**Performance Goals**:
- Discover online AirPort Express (or connect via direct IP) and render Base Station + AirPlay status in under 10 seconds
- View, edit, confirm, and persist AirPlay settings on A1392 in under 60 seconds with verified re-read
- Responsive 60 fps native Liquid Glass UI transitions on Apple Silicon

**Constraints**:
- Zero Rosetta 2, x86_64 binaries, deprecated macOS APIs, or private AirPort frameworks
- Zero emojis across all user-facing screens, alerts, menus, notifications, and documentation
- Error-only backend logging with zero plaintext secrets and bounded disk usage (14 days / 10 MB)
- Non-destructive read-only reference analysis (`AirPort Utility.app` must never be modified or committed)
- Explicit user confirmation and impact warnings required before any hardware write, restart, factory reset, raw property edit, or firmware flash

**Scale/Scope**: Home and small-office networks (1–20 AirPort base stations); primary verification device is AirPort Express 2nd Generation A1392 (`AirPort10,115`, firmware `7.8.1`, observed online at `Sky-Lounge-APE.local.` / AirPlay speaker `Sky Lounge`).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design.*

| Principle | Status | Verification Notes |
|-----------|--------|--------------------|
| **I. Native Apple Silicon & Future-Proof Independence** | PASS | Pure Swift 6.4 / SwiftUI / `Network.framework` / `Security.framework` / `CryptoKit` targeting `arm64`. No Rosetta 2, x86_64, deprecated APIs, or private Apple frameworks. |
| **II. 1:1 Functional Parity & AirPlay 2 Priority** | PASS | Covers Base Station, AirPlay/AirPlay 2, Internet, Wireless, Network, Auxiliary Hardware (Printers/Disks), Maintenance, Backups, Firmware, and Advanced Options, with A1392 AirPlay 2 as P1 target. |
| **III. Modern macOS UI (Liquid Glass)** | PASS | Uses macOS 26+ SwiftUI `NavigationSplitView`, `GlassEffectContainer`, and `.glassEffect(.regular.interactive())` on navigation/control chrome; clean, high-contrast content surfaces; SF Symbols only; zero emojis. |
| **IV. Clean-Room & Open-Source Legal Hygiene** | PASS | All protocol and UI code is authored clean-room; `AirPort Utility.app/` is excluded in `.gitignore` and never committed; no proprietary assets redistributed. |
| **V. Non-Destructive Reference Analysis & Safe Device Operations** | PASS | Live probing used read-only mDNS lookup only; `AirPort Utility.app` untouched; `SafetyGuard` enforces confirmation tokens, diff previews, self-lockout warnings, and isolated Firmware Maintenance warnings. |
| **VI. Protocol Observability & Verification** | PASS | `AirPortCore` isolates ACP framing, parsing, serialization, and diffing behind testable Swift modules with sanitized fixtures and secret-redacted, error-only structured logging. |

*Post-Design Re-Check*: All 6 gates remain PASS after Phase 1 data model, contracts, and quickstart design.

## Project Structure

### Documentation (this feature)

```text
specs/001-airport-express-utility/
├── plan.md                         # This file (/speckit-plan output)
├── research.md                     # Phase 0 technical decisions & live read-only findings
├── data-model.md                   # Phase 1 domain entities, validation rules, state machine
├── quickstart.md                   # Phase 1 runnable validation scenarios
├── contracts/
│   ├── airport-core-api.md         # Shared Swift core protocols & error-handling contract
│   └── web-ui-api.md               # Phase 2 HTTPS Web UI REST API contract
├── checklists/
│   └── requirements.md             # Spec quality checklist (16/16 passing)
└── tasks.md                        # Phase 2 output (/speckit-tasks - NOT created here)
```

### Source Code (repository root)

```text
Package.swift

Sources/
├── AirPortCore/                    # Shared cross-platform library (Phase 1 & 2)
│   ├── Discovery/                  # DiscoveryProvider, NetworkDiscoveryProvider, direct IP resolver
│   ├── Protocol/
│   │   └── ACP/                    # Clean-room ACP framing, crypto, command codecs, property map
│   ├── Models/                     # BaseStation, AirPlay, Config, Advanced, Backup, Firmware, Error models
│   ├── Services/                   # ConfigurationService, BackupService, FirmwareService, DiagnosticsService
│   ├── Storage/                    # CredentialStore (Keychain / InMemory / Phase 2 OS adapters)
│   ├── Logging/                    # ErrorLogStore (error-only JSONL, redaction filter, rotation/cleanup)
│   └── Safety/                     # SafetyGuard (diff preview, self-lockout check, confirmation tokens)
│
├── AirPortExpressApp/              # Phase 1 native ARM64 macOS Liquid Glass desktop app
│   ├── App/                        # App entry point, menus, preferences, background monitor
│   ├── ViewModels/                 # Observable view models coordinating AirPortCore
│   └── Views/
│       ├── Topology/               # Inventory sidebar, network topology overview, Configure Other sheet
│       ├── AirPlay/                # AirPlay & AirPlay 2 settings, HomeKit-managed notice
│       ├── Configuration/          # Base Station, Internet, Wireless, Network, Auxiliary Hardware tabs
│       ├── Advanced/               # Isolated Advanced Options (SNMP, syslog, LED, radio, Ethernet, raw inspector)
│       ├── Firmware/               # Isolated Firmware Maintenance view with bricking/safety warnings
│       └── Components/             # Shared Liquid Glass controls, diff/confirmation sheets, friendly error banners
│
├── AirPortWebServer/               # Phase 2 cross-platform password-protected HTTPS Web UI
│   ├── Server/                     # HTTP/TLS listener and lifecycle
│   ├── Auth/                       # Password hashing, session cookies, idle expiration, rate limiter
│   ├── Routes/                     # REST handlers matching contracts/web-ui-api.md
│   ├── TLS/                        # Self-signed certificate generation & user cert loader
│   └── StaticWebUI/                # Embedded, clean, professional, emoji-free HTML/CSS/JS UI
│
└── AirPortCLI/                     # Optional headless diagnostic and scripting CLI

Tests/
├── AirPortCoreTests/
│   ├── Fixtures/                   # Sanitized ACP packet & backup fixtures (no secrets)
│   ├── ProtocolTests/              # ACP header/payload/codec deterministic tests
│   ├── SafetyTests/                # Confirmation token & self-lockout guard tests
│   ├── BackupTests/                # .baseconfig and .apxconfig round-trip tests
│   └── LoggingTests/               # Error-only policy, secret redaction, 14d/10MB cleanup tests
└── AirPortWebServerTests/          # Auth gate, HTTPS default, session expiry, rate-limit tests

Scripts/
└── bundle-macos-app.sh             # Packages native ARM64 .app bundle from SwiftPM build
```

**Structure Decision**: A single Swift Package Manager workspace maximizes code reuse between the Phase 1 native macOS Liquid Glass app (`AirPortExpressApp`) and the Phase 2 cross-platform HTTPS Web UI (`AirPortWebServer`), keeps `AirPortCore` 100% independently testable via `swift test`, and requires no full Xcode installation for building or testing.

## Complexity Tracking

> None — all Constitution Check gates pass without violations.
