# Contributing to AirPortExpress

Thank you for your interest in contributing to AirPortExpress. This project was structured and managed using [Spec Kit](https://github.com/github/spec-kit) (`.specify/` and `specs/`).

## Project Structure

```text
Package.swift                       # Multi-target Swift Package Manager manifest
Scripts/
└── bundle-macos-app.sh             # Packages AirPortExpress.app and verifies linked frameworks
Sources/
├── AirPortCore/                    # Shared cross-platform library
│   ├── Discovery/                  # Bonjour/mDNS discovery and direct IP resolution
│   ├── Logging/                    # Error-only JSONL logger, secret redactor, and retention pruning
│   ├── Models/                     # Domain models, validation rules, and user-facing error types
│   ├── Protocol/ACP/               # Clean-room Apple Configuration Protocol framing, crypto, and client
│   ├── Safety/                     # Diff previews, self-lockout checks, and confirmation tokens
│   ├── Services/                   # Inspection, AirPlay, Configuration, Backup, Firmware, and Advanced services
│   └── Storage/                    # OS credential store adapters and session-only memory fallback
├── AirPortExpressApp/              # Native ARM64 macOS SwiftUI Liquid Glass desktop application
│   ├── App/                        # App entry point, menus, preferences, background monitor
│   ├── ViewModels/                 # Observable state and service coordination
│   └── Views/                      # Topology, AirPlay, Core Config, Advanced, Firmware, and shared components
├── AirPortWebServer/               # Cross-platform password-protected HTTPS Web UI server
│   ├── Auth/                       # Password hashing, session cookies, and rate limiting
│   ├── Routes/                     # REST API handlers
│   ├── Server/                     # Server bootstrap and lifecycle
│   ├── StaticWebUI/                # Embedded HTML/CSS/JS console
│   └── TLS/                        # HTTPS defaults and certificate configuration
└── AirPortCLI/                     # Headless discovery and diagnostics CLI
Tests/
├── AirPortCoreTests/               # Protocol, safety, backup, and logging unit tests
└── AirPortWebServerTests/          # Web server authentication, TLS, and rate-limiting tests
docs/
└── USER_MANUAL.md                  # End-user manual outline
```

## Core Principles

Contributors are expected to follow these project principles:

1. **Clean-Room Open-Source Hygiene**: Write all protocol, service, and UI code from scratch. Never commit proprietary binaries, decompiled code, extracted third-party assets, `.app` bundles, packet captures, or real network credentials.
2. **Native Apple Silicon & Public APIs**: Keep the macOS app native (`arm64`) using public Apple SDKs (`SwiftUI`, `Network`, `Security`, `CryptoKit`). Do not introduce private frameworks, deprecated APIs, or Rosetta dependencies.
3. **Modern macOS UI & Straightforward UX**: Use native macOS Liquid Glass styling for navigation and control chrome while keeping content views clean, uncluttered, and easy to understand. Keep all interfaces strictly professional and completely free of emojis.
4. **Safe Device Operations**: Any action that writes configuration, restarts a device, edits raw properties, resets to defaults, or flashes firmware must go through `SafetyGuard` with a clear diff/impact preview and explicit user confirmation.
5. **User-Friendly Errors & Redacted Error-Only Logging**: Surface concise, plain-language, actionable errors in the UI. Log detailed diagnostics exclusively for error events, redact all secrets before writing, and enforce automatic log rotation/cleanup.
6. **Testability**: Keep protocol codecs, validation, backup round-trips, and safety guards modular with deterministic tests in `Tests/`.

## Development Workflow

Run the build and test suite before opening a pull request:

```bash
# On macOS when Xcode is installed alongside Command Line Tools:
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test

# Verify the macOS bundle links only public frameworks:
./Scripts/bundle-macos-app.sh
```

Keep [CHANGELOG.md](CHANGELOG.md) updated under `[Unreleased]` for any user-facing changes.
