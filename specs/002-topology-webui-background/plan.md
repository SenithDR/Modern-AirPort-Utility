# Implementation Plan: Visual Network Layout, Embedded Web UI, Custom TLS Certificates, and Background Mode

**Branch**: `002-topology-webui-background` | **Date**: 2027-01-01 | **Spec**: [spec.md](file:///Users/senith/PersonalProjects/AirPortExpress/specs/002-topology-webui-background/spec.md)

**Input**: Feature specification from `/specs/002-topology-webui-background/spec.md`

## Summary

Add four cohesive capabilities to **Tarmac** while preserving a single self-contained ARM64 macOS `.app` bundle and public Apple frameworks only:
1. An on-demand standalone **Network Layout** window showing the upstream Internet node, wired vs. wireless links, status badges, AirPlay speaker names, and quick jump to the main window.
2. A self-contained **Embedded HTTPS Web UI** running in-process via a new `AirPortWebCore` library target and `Network.framework` (`NWListener` + `NWProtocolTLS`), defaulting to port `3232` on `0.0.0.0` (with optional localhost-only toggle) and clear port-conflict handling.
3. **Custom TLS Certificate** selection in Settings supporting both PEM certificate/key pairs and PKCS#12 bundles with cryptographic validation, metadata display, automatic self-signed fallback, and safe error logging.
4. **Background Mode, Launch at Login, Single-Instance Activation, and Menu Bar Controls** strictly gated on the embedded Web UI being enabled, always hiding the Dock icon while running in the background and restoring the single running instance when reopened from Spotlight, Applications, or Finder.

## Technical Context

**Language/Version**: Swift 6.0 (strict concurrency)

**Primary Dependencies**: Public Apple SDKs only (`SwiftUI`, `AppKit`, `Foundation`, `Network`, `Security`, `CryptoKit`, `ServiceManagement`, `UniformTypeIdentifiers`)

**Storage**: `UserDefaults` for non-sensitive settings (`EmbeddedWebUISettings`, `TLSCertificateProfile` metadata, `BackgroundRuntimeSettings`); macOS Keychain for Web UI admin password (`com.tarmac.utility.webui`) and automatic/custom TLS identities (`com.tarmac.utility.webui.tls`)

**Testing**: Swift Testing (`swift test` across `AirPortCoreTests` and `AirPortWebServerTests`)

**Target Platform**: macOS 26.0+ on Apple Silicon (`arm64`) primary; `AirPortWebCore` + `AirPortWebServer` CLI preserve cross-platform compatibility

**Project Type**: Native macOS desktop application + shared Swift library + cross-platform CLI/Web Server

**Performance Goals**: Network Layout opens instantly (<100ms render); Embedded Web UI starts/restarts in <1s; port conflicts surface immediately

**Constraints**: Single self-contained `Tarmac.app` binary (zero sidecar executables), zero private Apple frameworks, zero emojis, zero em-dashes, error-only secret-redacted logging

**Scale/Scope**: Home/small-office LAN (1 to 20 AirPort base stations), single macOS user session

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status (Pre-Design) | Status (Post-Design) | Notes |
|-----------|---------------------|----------------------|-------|
| I. Native Apple Silicon & Future-Proof Independence | PASS | PASS | Public SDKs only (`Network`, `Security`, `CryptoKit`, `ServiceManagement`, `SwiftUI`, `AppKit`); no private frameworks |
| II. 1:1 Functional Parity & AirPlay 2 Priority | PASS | PASS | Adds classic AirPort Utility visual topology map displaying AirPlay speaker names prominently |
| III. Modern macOS UI (Liquid Glass) | PASS | PASS | Native SwiftUI standalone window, Liquid Glass styling, emoji-free SF Symbols, native `NSOpenPanel` and `NSStatusItem` |
| IV. Clean-Room & Open-Source Legal Hygiene | PASS | PASS | Pure Swift X.509 self-signed generator; no third-party proprietary SDKs or copied Apple assets |
| V. Non-Destructive Reference Analysis & Safe Device Operations | PASS | PASS | Read-only topology view; Web UI requires password and HTTPS by default; never touches `AirPort Utility.app` |
| VI. Protocol Observability & Verification | PASS | PASS | Unit tests for topology derivation, port validation, PEM/PKCS#12 validation, and Web UI gating; redacted error-only logging |

No Constitution violations exist.

## Project Structure

### Documentation (this feature)

```text
specs/002-topology-webui-background/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── embedded-webui-and-runtime.md
├── checklists/
│   └── requirements.md
└── spec.md
```

### Source Code (repository root)

```text
Package.swift                                          # Add AirPortWebCore library target

Sources/
├── AirPortCore/
│   └── Models/
│       └── NetworkTopologyModels.swift                # NetworkTopologyNode, NetworkTopologyLink, derivation
├── AirPortWebCore/                                    # Extracted shared Web UI library
│   ├── Auth/
│   │   └── WebAuthManager.swift
│   ├── Routes/
│   │   └── DeviceRoutes.swift
│   ├── Server/
│   │   ├── AirPortWebServer.swift
│   │   └── EmbeddedHTTPSServer.swift                  # NWListener + NWProtocolTLS HTTP/1.1 server
│   ├── StaticWebUI/
│   │   └── WebUIResources.swift
│   └── TLS/
│       ├── TLSConfigurationProvider.swift
│       ├── TLSCertificateManager.swift                # PEM pair, PKCS#12, and SecIdentity validation
│       └── SelfSignedCertificateGenerator.swift       # Clean-room CryptoKit X.509 v3 DER generator
├── AirPortWebServer/
│   └── main.swift                                     # Thin CLI wrapper importing AirPortWebCore
└── AirPortExpressApp/
    ├── App/
    │   ├── AirPortExpressApp.swift                    # Add Network Layout Window scene + AppDelegate adaptor
    │   └── BackgroundRuntimeController.swift          # SMAppService, activation policy, single instance, NSStatusItem
    ├── ViewModels/
    │   └── AppViewModel.swift                         # Web UI, TLS, and Background settings state & actions
    └── Views/
        ├── Configuration/
        │   └── AppPreferencesView.swift               # Embedded Web UI, Custom TLS, and Background Mode sections
        └── Topology/
            ├── NetworkLayoutView.swift                # Standalone visual topology diagram window
            └── TopologyView.swift                     # Add on-demand "Network Layout" button

Tests/
├── AirPortCoreTests/
│   └── TopologyTests/
│       └── NetworkTopologyTests.swift
└── AirPortWebServerTests/
    ├── TLSCertificateManagerTests.swift
    └── EmbeddedWebServerTests.swift
```

**Structure Decision**: Extracting `AirPortWebCore` keeps `Tarmac.app` strictly single-binary and self-contained while avoiding duplication with the existing `AirPortWebServer` CLI and test suite.

## Complexity Tracking

No Constitution violations require justification.
