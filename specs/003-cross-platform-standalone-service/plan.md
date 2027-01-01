# Implementation Plan: Cross-Platform Standalone Service and Docker Deployment

**Branch**: `003-cross-platform-standalone-service` | **Date**: 2027-01-01 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/003-cross-platform-standalone-service/spec.md`

## Summary

Build `tarmac-service`, a cross-platform standalone headless service for managing AirPort Express (2nd Generation, A1392) and AirPlay 2 devices without requiring a desktop GUI, compiler, or external runtime. The service will be implemented in Go 1.23+ (`CGO_ENABLED=0`) under `standalone/`, producing single-file static binaries for Linux (`amd64`, `arm64`), Windows (`amd64`, `arm64`), and macOS (`arm64`), plus a multi-architecture (`linux/amd64`, `linux/arm64`) distroless Docker image published to `ghcr.io`. It embeds the full-parity Liquid Glass Web UI and installable PWA directly inside the binary, provides an interactive first-run configuration helper with automatic port availability checking (default `3232`), integrates with native OS service managers (`systemd`, Windows SCM, `launchd`), and supports a locked first-run browser setup mode when started non-interactively without a password. The existing pure Apple Silicon Swift/SwiftUI macOS app (`Tarmac.app`) remains untouched.

## Technical Context

**Language/Version**: Go 1.23+ (`CGO_ENABLED=0`) for the standalone service (`standalone/`); existing Swift 6.0 / SwiftUI macOS 26+ desktop app (`Sources/`) remains unchanged.

**Primary Dependencies**: Go standard library (`net/http`, `crypto/tls`, `crypto/x509`, `crypto/ecdsa`, `crypto/aes`, `crypto/cipher`, `crypto/sha256`, `embed`, `os/signal`, `encoding/json`, `encoding/xml`, `net`) plus minimal MIT/BSD Go modules (`golang.org/x/crypto` for scrypt/PBKDF2/SRP-6a helpers, `golang.org/x/term` for masked password prompts, `golang.org/x/sys` for Windows SCM and POSIX file permissions).

**Storage**: Single configurable persistent data directory containing `config.json` (`0600` permissions), `tls/` (certificate and private key), `vault.enc` + `vault.key` (opt-in AES-256-GCM encrypted device passwords), `known-devices.json`, `backups/`, and `logs/errors.jsonl`.

**Testing**: `go test ./...` covering unit tests, ACP protocol fixture parity against `AirPortCore`, HTTP contract tests, port conflict detection, vault encryption/clearing, locked setup-mode enforcement, and log redaction/pruning; plus `docker build` and Compose smoke tests.

**Target Platform**: Native compiled binaries for Linux (`amd64`, `arm64`), Windows (`amd64`, `arm64`), and macOS (`arm64`); multi-arch Docker image for `linux/amd64` and `linux/arm64`.

**Project Type**: Cross-platform standalone service CLI, embedded HTTPS Web UI/PWA server, and Docker container deployment.

**Performance Goals**: Container readiness health check passing in under 15 seconds (`SC-004`), graceful shutdown within 10 seconds of `SIGTERM`/`SIGINT` (`SC-004`), interactive first-run setup completed in under 3 minutes (`SC-001`), idle memory footprint under 30 MB.

**Constraints**: Zero external runtime dependencies for native binaries (`FR-001`); zero plaintext passwords on disk, CLI output, or logs (`SC-005`); error-only redacted logs capped at 14 days and 10 MB total (`FR-021`, `SC-007`); professional emoji-free UI and CLI output with zero em-dashes (`FR-020`); HTTPS enabled by default with explicit opt-in plain HTTP only for reverse-proxy deployments (`FR-006`).

**Scale/Scope**: Home and small-office LAN deployments managing 1 to 20 AirPort Express / base station devices simultaneously from desktop and mobile browsers.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Assessment |
|-----------|--------|------------|
| I. Native Apple Silicon & Future-Proof Independence | PASS (with Complexity Tracking) | The existing `Tarmac.app` macOS desktop application remains 100% pure native ARM64 Swift/SwiftUI using public Apple SDKs only. The new `standalone/` Go target is strictly additive to deliver zero-dependency native binaries on Linux, Windows, and macOS plus tiny multi-arch containers (`FR-001`, `FR-013`). |
| II. 1:1 Functional Parity & AirPlay 2 Priority | PASS | Reuses the exact ACP protocol specification, property keys, `.baseconfig`/`.apxconfig` formats, strict `.basebinary` firmware verification, and Liquid Glass Web UI parity targeting AirPort Express (2nd Generation, A1392) and AirPlay 2. |
| III. Modern macOS UI (Liquid Glass) | PASS | `Tarmac.app` macOS UI is untouched. The standalone service serves the identical Liquid Glass responsive Web UI / PWA already built for the embedded macOS Web UI. |
| IV. Clean-Room & Open-Source Legal Hygiene (NON-NEGOTIABLE) | PASS | All Go code is original clean-room implementation using only MIT/BSD-licensed standard/x libraries. No Apple binaries, private headers, or proprietary assets are included. |
| V. Non-Destructive Reference Analysis & Safe Device Operations (NON-NEGOTIABLE) | PASS | `AirPort Utility.app` is untouched. All mutating ACP operations, firmware flashes, restarts, and factory resets retain explicit confirmation flows and strict `.basebinary` magic/product-ID/Adler-32 validation. |
| VI. Protocol Observability & Verification | PASS | ACP packet framing, crypto, property codec, and firmware verification are isolated in independently testable Go packages with sanitized fixtures. Logs record errors only, redact secrets/identifiers, and self-prune (`14 days` / `10 MB`). |

Post-design re-check: All gates remain PASS. Zero violations of non-negotiable Principles IV and V.

## Project Structure

### Documentation (this feature)

```text
specs/003-cross-platform-standalone-service/
├── plan.md              # This implementation plan
├── research.md          # Phase 0 architectural decisions
├── data-model.md        # Phase 1 entities, schemas, and state transitions
├── quickstart.md        # Phase 1 end-to-end validation scenarios
├── checklists/
│   └── requirements.md  # Specification quality checklist
└── contracts/
    ├── cli-contract.md    # CLI commands, flags, setup prompts, exit codes
    ├── http-api.md        # REST API, setup lock, health check, settings
    └── docker-contract.md # Multi-arch Dockerfile, env vars, Compose, shutdown
```

### Source Code (repository root)

```text
standalone/
├── go.mod
├── go.sum
├── cmd/
│   └── tarmac-service/
│       └── main.go              # CLI entrypoint, command dispatch, signal handling
├── internal/
│   ├── acp/                     # Clean-room ACP TCP client, framing, property codec, CFB0
│   ├── airplay/                 # AirPlay 2 configuration models and mapping
│   ├── config/                  # config.json load/save, env overrides, 0600 permissions
│   ├── crypto/                  # Password hashing (scrypt/constant-time) and AES-256-GCM vault
│   ├── discovery/               # Cross-platform mDNS (_airport._tcp.local.) + direct-IP connect
│   ├── firmware/                # Apple catalog fetch + strict .basebinary verification
│   ├── logging/                 # Error-only JSONL logger, redaction, 14d/10MB pruning
│   ├── service/                 # Native OS service adapters (systemd, Windows SCM, launchd)
│   ├── setup/                   # Interactive first-run helper, port probe, masked prompts
│   ├── storage/                 # Known devices store and .baseconfig/.apxconfig export
│   ├── tlsutil/                 # ECDSA P-256 self-signed cert gen + custom PEM validator
│   └── web/                     # HTTPS/HTTP server, auth middleware, setup lock, REST router
└── webassets/                   # Embedded Liquid Glass HTML/CSS/JS, manifest, sw.js, icons

docker/
├── Dockerfile                   # Multi-stage golang:1.23-alpine -> distroless/static:nonroot
└── compose.yaml                 # Host-network default (Linux) + commented bridge-mode example

.github/
└── workflows/
    └── release-standalone.yml   # Cross-compile binaries + publish multi-arch image to ghcr.io
```

**Structure Decision**: Keep the existing Swift package (`Package.swift`, `Sources/`, `Tests/`) completely intact for `Tarmac.app`, and isolate the cross-platform standalone service under `standalone/` with container files under `docker/` and release automation under `.github/workflows/release-standalone.yml`.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| Second language/toolchain (`Go` in `standalone/`) alongside `Swift` in `Sources/` | `FR-001` requires zero-dependency single static native binaries for Linux, Windows, and macOS, and `FR-013` requires tiny multi-arch (`amd64`/`arm64`) Docker images on `ghcr.io`. | Swift static cross-compilation to Windows and Linux `amd64`/`arm64` from macOS is fragile, pulls heavy runtime libraries (glibc/FoundationNetworking/libdispatch), and lacks a lightweight native Windows SCM/mDNS story; `Tarmac.app` itself remains 100% pure Swift/SwiftUI. |
