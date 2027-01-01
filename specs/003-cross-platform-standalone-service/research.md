# Phase 0 Research: Cross-Platform Standalone Service and Docker Deployment

**Feature**: `003-cross-platform-standalone-service` | **Date**: 2027-01-01

## 1. Implementation Language and Packaging

- **Decision**: Implement `tarmac-service` in Go 1.23+ with `CGO_ENABLED=0` under `standalone/`, keeping the existing Swift 6.0 / SwiftUI macOS desktop app (`Sources/`) unchanged.
- **Rationale**: Go cross-compiles clean, single-file static binaries for `linux/amd64`, `linux/arm64`, `windows/amd64`, `windows/arm64`, and `darwin/arm64` from a single host with zero runtime dependencies (`FR-001`), includes production-grade `crypto/tls`, `net/http`, `embed`, and `os/signal` in the standard library, and produces minimal distroless Docker images (`FR-013`).
- **Alternatives considered**:
  - *Swift on Linux/Windows*: Requires large runtime libraries, lacks straightforward macOS-to-Windows cross-compilation, and `Sources/AirPortWebCore` currently imports Apple-only `Network` and `Security` frameworks.
  - *Rust*: Strong static binary story, but not currently installed in the local development environment (`go 1.23.4` and `docker 29.5.2` are already installed) and adds heavier cross-compilation toolchain setup.

## 2. Password Hashing and Opt-In Device Password Vault

- **Decision**: Hash the Web UI login password using `scrypt` (`N=32768, r=8, p=1, keyLen=32`) with a 32-byte cryptographically random salt and constant-time comparison (`FR-005`). Store AirPort base station passwords in memory only by default, and when the user enables `persistDevicePasswords` in Web UI Settings, encrypt them at rest with AES-256-GCM in `<data-dir>/vault.enc` using a randomly generated 32-byte key in `<data-dir>/vault.key` with `0600` permissions (`FR-023`, `SC-005`).
- **Rationale**: Provides strong resistance to offline brute-force attacks for the Web UI password, satisfies zero-plaintext-on-disk guarantees, and works identically on Linux, Windows, macOS, and inside Docker containers without relying on a desktop Keychain.
- **Alternatives considered**:
  - *Plain SHA-256 stretching*: Less memory-hard than `scrypt`.
  - *OS-only credential stores (`libsecret`, Credential Manager, Keychain)*: Unavailable inside headless Linux servers and Docker containers; an AES-256-GCM file vault keeps behavior consistent across all targets.

## 3. Native OS Background Service Integration

- **Decision**: Implement a small `internal/service` adapter package with build-tagged backends:
  - **Linux**: `systemd` unit file (`/etc/systemd/system/tarmac-service.service` for system scope, or `~/.config/systemd/user/tarmac-service.service` as `--user` fallback when lacking root privileges).
  - **Windows**: Windows Service Control Manager (SCM) via `golang.org/x/sys/windows/svc` and `mgr`.
  - **macOS**: `launchd` property list (`/Library/LaunchDaemons/com.tarmac.service.plist` for system scope, or `~/Library/LaunchAgents/com.tarmac.service.plist` for user scope).
- **Rationale**: Delivers native boot auto-start, restart-on-failure, and clean `install|start|stop|restart|status|uninstall` lifecycle commands (`FR-009`, `FR-010`, `FR-011`) with zero external wrapper tools like NSSM.
- **Alternatives considered**:
  - *Third-party wrappers (NSSM, supervisord)*: Violates the single-binary, zero-dependency requirement (`FR-001`).

## 4. Non-Interactive Locked First-Run Browser Setup Mode

- **Decision**: When `tarmac-service run` starts with no TTY and no Web UI password hash in `config.json` (and no `TARMAC_WEB_PASSWORD` environment variable), start the server in locked setup mode (`setupRequired = true`). Serve only static UI assets, `GET /health`, `GET /api/setup/status`, and `POST /api/setup`; return `423 Locked` (`SETUP_REQUIRED`) for every device, topology, firmware, and settings endpoint until a visitor sets and confirms a password. Once saved, permanently disable `POST /api/setup`.
- **Rationale**: Matches the clarification decision for `FR-012`, prevents blocking indefinitely in Docker or headless scripts, and ensures no device management routes are reachable without authentication.
- **Alternatives considered**:
  - *Fail fast on missing password*: Rejected during clarification in favor of locked browser setup mode for smoother first-run container onboarding.
  - *Print random one-time password to logs*: Rejected to avoid leaving generated secrets in container logs.

## 5. TLS Certificate Modes and Reverse-Proxy HTTP Option

- **Decision**: Default to HTTPS using an automatically generated ECDSA P-256 self-signed X.509 certificate valid for 365 days with SAN entries for `localhost`, `127.0.0.1`, `::1`, and local hostnames/IPs, stored in `<data-dir>/tls/`. Support custom PEM certificate and key files validated as a matching pair before binding. Support an explicit opt-in plain HTTP mode (`tlsMode: "http"`) with a clear warning that it should only be used behind a TLS-terminating reverse proxy or on localhost (`FR-006`).
- **Rationale**: Guarantees encrypted transport by default while removing double-TLS friction for users deploying behind Nginx, Traefik, or Caddy.
- **Alternatives considered**:
  - *Strict HTTPS only*: Rejected during clarification because reverse-proxy home-lab deployments are common.

## 6. Cross-Platform Discovery and Container Networking

- **Decision**: Implement pure-Go multicast DNS browsing for `_airport._tcp.local.` on UDP `5353` alongside direct-IP connection (`Configure Other`). Document `network_mode: host` as the recommended Linux Docker setting for automatic mDNS discovery and bridge mode (`-p 3232:3232`) with direct-IP connection for Docker Desktop on macOS/Windows or routed subnets (`FR-022`).
- **Rationale**: Keeps `CGO_ENABLED=0` compatibility with no `avahi`/`libdns_sd` dependency while explaining container networking tradeoffs accurately.
- **Alternatives considered**:
  - *CGO wrapper around system Avahi/Bonjour*: Breaks static cross-compilation and increases container image size.

## 7. Container Image and Release Distribution

- **Decision**: Build a multi-stage `docker/Dockerfile` compiling with `golang:1.23-alpine` (`CGO_ENABLED=0`) into `gcr.io/distroless/static-debian12:nonroot`, exposing port `3232`, declaring `VOLUME /data`, and using `/tarmac-service healthcheck` for `HEALTHCHECK`. Automate GitHub Releases for native binaries and multi-arch (`linux/amd64`, `linux/arm64`) image pushes to `ghcr.io` via `.github/workflows/release-standalone.yml` (`FR-001`, `FR-013`).
- **Rationale**: Distroless static runtime keeps image size small, runs as non-root, and has no shell or package manager attack surface; `ghcr.io` integrates directly with the repository.
- **Alternatives considered**:
  - *Alpine runtime with shell*: Slightly larger attack surface and unnecessary because the binary is fully static and includes a built-in `healthcheck` subcommand.
