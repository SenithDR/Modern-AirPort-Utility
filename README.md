# AirPortExpress

A clean-room, future-proof replacement for Apple's retiring AirPort Utility, designed with a primary focus on AirPort Express hardware operating as AirPlay 2 audio receivers (such as the 2nd-generation A1392).

## Overview

Apple plans to retire the official AirPort Utility application in a future macOS release. This project provides 1:1 functional parity for discovering, inspecting, configuring, and maintaining AirPort base stations—while keeping the everyday experience straightforward, uncluttered, and strictly professional.

## Key Features

- **Native Apple Silicon (ARM64) macOS App (`AirPortExpressApp`)**: Built with Swift 6.4, SwiftUI, `Network.framework`, `Security.framework`, and `CryptoKit` using modern macOS Liquid Glass chrome (`GlassEffectContainer`, `.glassEffect(.regular.interactive())`). Zero Rosetta 2, deprecated APIs, or private AirPort frameworks.
- **Cross-Platform HTTPS Web UI (`AirPortWebServer`)**: Optional password-protected Web UI sharing `AirPortCore` for macOS, Linux, and Windows. Local HTTPS is enabled by default, with explicit `--allow-http` opt-in for reverse-proxy or localhost-only deployments, `HttpOnly; SameSite=Strict` session cookies, and brute-force rate limiting (`429`).
- **AirPlay 2 First-Class Workflow**: Dedicated discovery, status inspection, live diagnostics, and configuration for AirPort Express A1392 devices used as AirPlay 2 audio endpoints, including clear detection of HomeKit-managed settings.
- **Core AirPort Utility Parity**: Base Station, Internet (DHCP/Static/PPPoE/IPv6), Wireless (including Wi-Fi Off and Join/Client Mode), Network (Bridge Mode, DHCP Only, DHCP and NAT), model-gated USB Printer/WPS and Disks/File Sharing, Restart, and Factory Reset.
- **Dual-Format Backups**: Bidirectional `.baseconfig` (Apple property-list interoperability) and native full-fidelity `.apxconfig` (JSON preserving Advanced Options), supporting full and selective restore.
- **Isolated Firmware Maintenance**: Separated firmware area supporting local `.basebinary` files and optional catalog lookup, enforcing hardware model matching, Adler-32/SHA-256 integrity checks, and prominent bricking warnings.
- **Advanced Options (Power-User Controls)**: Isolated section exposing SNMP (`syPR`), remote syslog, device log viewer, status LED behavior, wireless radio tuning (transmit power 10-100%, multicast rate, interference robustness), Ethernet speed/duplex, AirPlay 2 diagnostics, and a guarded raw property inspector.
- **Straightforward, Zero-Emoji UX & Safe Logging**: Plain-language, actionable frontend error messages paired with error-only backend JSONL logging that redacts all secrets and automatically prunes entries older than 14 days or exceeding 10 MB.

## Build, Test, and Run

Requires macOS 26+ / 27+ on Apple Silicon with Swift 6.4 / Xcode 27+.

```bash
# Build all targets
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build

# Run the Swift Testing suite
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test

# Run live read-only network discovery
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift run AirPortCLI discover

# Package native ARM64 macOS .app bundle (verifies zero private framework links)
./Scripts/bundle-macos-app.sh

# Start the Phase 2 password-protected Web UI server
AIRPORT_WEB_PASSWORD="your-strong-password" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift run AirPortWebServer
```

## Clean-Room & Safety Principles

All development follows the project constitution in [`.specify/memory/constitution.md`](.specify/memory/constitution.md):

- No Apple binaries, decompiled source code, extracted proprietary assets, or `AirPort Utility.app` bundles are ever committed to this repository.
- Local reference copies of `AirPort Utility.app` and live hardware probing remain strictly read-only.
- Every mutating operation requires explicit user confirmation with field-level diff previews and self-lockout warnings.

## Project Documentation

- **Constitution**: [`.specify/memory/constitution.md`](.specify/memory/constitution.md)
- **Feature Specification**: [`specs/001-airport-express-utility/spec.md`](specs/001-airport-express-utility/spec.md)
- **Implementation Plan**: [`specs/001-airport-express-utility/plan.md`](specs/001-airport-express-utility/plan.md)
- **Tasks**: [`specs/001-airport-express-utility/tasks.md`](specs/001-airport-express-utility/tasks.md)
- **User Manual (Outline)**: [`docs/USER_MANUAL.md`](docs/USER_MANUAL.md)

## Interoperability References

Community open-source research referenced strictly for interoperability understanding:

- `jackhumphries/airport-utility`
- `tdsojohn/airport-express-tools`
