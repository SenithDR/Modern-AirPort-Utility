# Tasks: Cross-Platform Standalone Service and Docker Deployment

**Input**: Design documents from `specs/003-cross-platform-standalone-service/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md)

**Tests**: Unit and contract test tasks are included in each phase to verify security invariants, port conflict detection, locked setup mode, vault encryption, and ACP protocol parity.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`[US1]`, `[US2]`, `[US3]`, `[US4]`)
- Every task includes exact repository file paths

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Initialize the standalone Go module, embed shared Web UI/PWA assets, and add cross-compilation tooling.

- [X] T001 Initialize Go 1.23+ module in `standalone/go.mod` with `golang.org/x/crypto`, `golang.org/x/term`, and `golang.org/x/sys` and create directory layout (`standalone/cmd/tarmac-service/`, `standalone/internal/{acp,airplay,config,crypto,discovery,firmware,logging,service,setup,storage,tlsutil,web}/`, `standalone/webassets/`, `docker/`, `.github/workflows/`)
- [X] T002 [P] Export shared Liquid Glass Web UI and PWA static assets (`index.html`, `manifest.webmanifest`, `sw.js`, `AppIcon-180.png`, `icon.svg`) into `standalone/webassets/` and add `//go:embed` loader in `standalone/webassets/embed.go`
- [X] T003 [P] Add version metadata in `standalone/internal/config/version.go` and cross-platform build script in `Scripts/build-standalone.sh` targeting `linux/amd64`, `linux/arm64`, `windows/amd64`, `windows/arm64`, and `darwin/arm64` (`CGO_ENABLED=0`)

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure required by all user stories (config, password hashing, error-only redacted logging, TLS certificates, clean-room ACP client, and foundational tests).

**CRITICAL**: No user story phase should begin until this phase is complete.

- [X] T004 Implement `StandaloneServiceConfig` (`schemaVersion: 1`, `port` range `1024..65535` default `3232`, `bindAddress` `"0.0.0.0"` or `"127.0.0.1"`, `tlsMode` `"self-signed"|"custom"|"http"`, `persistDevicePasswords` default `false`, `logMaxAgeDays: 14`, `logMaxTotalBytes: 10485760`) with `0600` file permissions and `TARMAC_*` env overrides in `standalone/internal/config/config.go` and `standalone/internal/config/paths.go`
- [X] T005 [P] Implement `scrypt` (`N=32768, r=8, p=1, keyLen=32`) password hashing with 32-byte random salt and constant-time comparison in `standalone/internal/crypto/password.go`
- [X] T006 [P] Implement error-only JSONL logger (`ErrorLogRecord` in `<data-dir>/logs/errors.jsonl`) with secret/identifier redaction and 14-day / 10 MB retention pruning in `standalone/internal/logging/logger.go`
- [X] T007 [P] Implement ECDSA P-256 self-signed X.509 certificate generation (365 days, SANs for localhost/loopback/local IPs) and custom PEM cert/key pair validation in `standalone/internal/tlsutil/tls.go`
- [X] T008 [P] Implement clean-room ACP TCP client, binary packet framing, SRP-6a/AES-128-CTR/CFB0 encrypted session, property codec, and AirPlay 2 domain mapping in `standalone/internal/acp/packet.go`, `standalone/internal/acp/crypto.go`, `standalone/internal/acp/session.go`, `standalone/internal/acp/codec.go`, `standalone/internal/acp/client.go`, and `standalone/internal/airplay/airplay.go`
- [X] T009 [P] Implement base HTTP/HTTPS server, `GET /health` endpoint (returning `{"status":"ok","setupRequired":<bool>}` with no secret leakage), and graceful `SIGINT`/`SIGTERM` shutdown scaffolding (<10s deadline) in `standalone/internal/web/server.go`
- [X] T010 Add unit tests for config validation, `scrypt` hashing, TLS cert validation, error-log redaction/pruning, and ACP protocol fixtures in `standalone/internal/config/config_test.go`, `standalone/internal/crypto/password_test.go`, `standalone/internal/tlsutil/tls_test.go`, `standalone/internal/logging/logger_test.go`, and `standalone/internal/acp/acp_test.go`

**Checkpoint**: Foundation ready; user story implementation can proceed in priority order or in parallel.

---

## Phase 3: User Story 1 - Interactive First-Run Configuration Helper (Priority: P1) MVP

**Goal**: Provide a safe, guided terminal first-run helper that checks port `3232` availability, prompts and re-verifies replacements, collects a masked Web UI password, configures TLS, saves `config.json` with `0600` permissions, and preserves existing data on reconfigure.

**Independent Test**: Run `tarmac-service setup --data-dir /tmp/tarmac-test` with port `3232` both free and occupied, verify conflict reporting and re-verification, masked password storage (`scrypt` hash only), TLS selection, data preservation on re-run, and clean non-interactive behavior.

- [X] T011 [P] [US1] Implement local TCP port availability prober and port range validator (`1024..65535`) in `standalone/internal/setup/portprobe.go`
- [X] T012 [US1] Implement interactive first-run setup helper (auto-check port `3232`, prompt/re-verify on conflict, LAN `"0.0.0.0"` vs. localhost `"127.0.0.1"` bind choice, masked password + confirmation requiring minimum 8 characters via `golang.org/x/term`, TLS mode selection with custom PEM validation and opt-in HTTP warning, preserving `known-devices.json`/`backups/`/`logs/`, printing Web UI URL and offering service install) in `standalone/internal/setup/wizard.go`
- [X] T013 [US1] Wire `setup` and `reset-password` CLI commands (minimum 8-character password validation) with TTY detection and exit codes (`0`, `1`, `2`, `3`, `4`) in `standalone/cmd/tarmac-service/main.go`
- [X] T014 [P] [US1] Add unit tests for port conflict detection/re-verification, invalid port/short/mismatched password rejection, reconfigure data preservation, and non-interactive guard in `standalone/internal/setup/wizard_test.go`

**Checkpoint**: User Story 1 is independently runnable and testable as the MVP slice.

---

## Phase 4: User Story 2 - Native Compiled Standalone Service Across Operating Systems (Priority: P1)

**Goal**: Deliver zero-dependency native compiled binaries with native OS background service adapters (`systemd`, `launchd`, Windows SCM), boot/login auto-start, restart-on-failure, idempotent lifecycle commands, and graceful `SIGINT`/`SIGTERM` shutdown.

**Independent Test**: On Linux, macOS, and Windows targets, cross-compile static binaries and verify `service install`, `status`, `stop`, `start`, `restart`, and `uninstall` succeed with plain-language status and no leaked secrets.

- [X] T015 [P] [US2] Define `ServiceManager` interface and `ServiceInstallationState` model (`installed`, `scope` `"system"|"user"|"none"`, `serviceName`, `running`, `autoStart`, `unitPath`, `message`) in `standalone/internal/service/manager.go`
- [X] T016 [P] [US2] Implement Linux `systemd` service adapter (`/etc/systemd/system/tarmac-service.service` with `~/.config/systemd/user/tarmac-service.service` fallback) in `standalone/internal/service/manager_linux.go`
- [X] T017 [P] [US2] Implement macOS `launchd` service adapter (`/Library/LaunchDaemons/com.tarmac.service.plist` with `~/Library/LaunchAgents/com.tarmac.service.plist` fallback) in `standalone/internal/service/manager_darwin.go`
- [X] T018 [P] [US2] Implement Windows Service Control Manager (SCM) adapter via `golang.org/x/sys/windows/svc` and `mgr` with clear elevation guidance in `standalone/internal/service/manager_windows.go`
- [X] T019 [US2] Wire `service install|start|stop|restart|status|uninstall`, `run` (using `standalone/internal/web/server.go`), `healthcheck`, and `version` subcommands plus graceful `SIGINT`/`SIGTERM` shutdown (<10s deadline) in `standalone/cmd/tarmac-service/main.go`
- [X] T020 [P] [US2] Add unit tests for unit/plist rendering, idempotent lifecycle commands, and cross-compile verification in `standalone/internal/service/manager_test.go`

**Checkpoint**: Native standalone binaries compile cleanly for all 5 OS/arch targets and manage background service lifecycle natively.

---

## Phase 5: User Story 3 - Docker-Based Installation and Container Operations (Priority: P2)

**Goal**: Support non-interactive multi-arch Docker deployments on `linux/amd64` and `linux/arm64` with persistent volume storage, locked first-run browser setup mode, `/health` readiness check, Compose configuration documenting host vs. bridge networking, and automated `ghcr.io` release workflows.

**Independent Test**: Start the container with a fresh volume and no `TARMAC_WEB_PASSWORD`, confirm `/health` passes in <15s, `/api/devices` returns `423 Locked` (`SETUP_REQUIRED`), `POST /api/setup` sets the password and permanently locks setup (`403`), volume data survives recreation, and stop signals exit cleanly within 10s.

- [X] T021 [P] [US3] Implement `GET /api/setup/status`, `POST /api/setup` (enforcing minimum 8-character password match), and locked browser setup middleware (`423 Locked` / `SETUP_REQUIRED` until configured, then permanent `403 Forbidden` / `SETUP_ALREADY_COMPLETED`) in `standalone/internal/web/setup_lock.go`
- [X] T022 [P] [US3] Create multi-stage `docker/Dockerfile` (`golang:1.23-alpine` builder to `gcr.io/distroless/static-debian12:nonroot`, `EXPOSE 3232`, `VOLUME /data`, `HEALTHCHECK` calling `/tarmac-service healthcheck --data-dir /data`)
- [X] T023 [P] [US3] Create `docker/compose.yaml` with `network_mode: host` (Linux mDNS default), commented bridge-mode port mapping (`3232:3232`) with direct-IP notes, persistent `tarmac-data:/data` volume, and `TARMAC_*` environment variables
- [X] T024 [P] [US3] Create GitHub Actions release workflow in `.github/workflows/release-standalone.yml` for cross-compiled GitHub Release binaries and multi-arch `ghcr.io` Docker images
- [X] T025 [US3] Add tests for locked setup mode enforcement, `/health` output (no secret leakage), and non-interactive container env startup in `standalone/internal/web/setup_lock_test.go`

**Checkpoint**: Docker image builds cleanly, enforces locked first-run setup mode, passes health checks, and handles graceful shutdown.

---

## Phase 6: User Story 4 - Headless Parity, Secret Protection, and Operational Diagnostics (Priority: P2)

**Goal**: Achieve 100% functional parity with the desktop app Web UI (AirPlay 2, Base Station, Internet, Wireless, Network, Advanced, Firmware, Layout, Backups), add opt-in AES-256-GCM device password persistence controlled in Web UI Settings (`FR-023`), and verify secret/log protections.

**Independent Test**: Authenticate to the standalone Web UI, exercise inspection, staging, AirPlay 2 edits, advanced configuration, strict `.basebinary` verification, backup export, and topology view; toggle `persistDevicePasswords` on/off and confirm `vault.enc`/`vault.key` are encrypted when enabled and deleted when disabled.

- [X] T026 [P] [US4] Implement opt-in AES-256-GCM `DevicePasswordVault` (`vault.enc` + `vault.key` with `0600` permissions, 12-byte GCM nonce, atomic delete on disable or clear) in `standalone/internal/crypto/vault.go`
- [X] T027 [P] [US4] Implement pure-Go mDNS `_airport._tcp.local.` discovery, `KnownDeviceStore` (`known-devices.json`), and `.baseconfig`/`.apxconfig` backup export in `standalone/internal/discovery/mdns.go` and `standalone/internal/storage/store.go`
- [X] T028 [P] [US4] Implement Apple firmware catalog fetcher and strict `.basebinary` verifier (`APPLE-FIRMWARE\0` magic, big-endian product ID bytes `16..<20`, trailing Adler-32 checksum) in `standalone/internal/firmware/firmware.go`
- [X] T029 [US4] Implement full-parity REST routes (`/api/auth/*`, `/api/devices`, `/api/topology`, `/api/devices/connect`, `/api/devices/:id/*`, `/api/firmware/catalog`) and standalone settings routes (`GET/POST /api/settings/service`, `POST /api/settings/password`, `POST/DELETE /api/settings/device-passwords`), persisting `persistDevicePasswords` to `config.json` and auto-hydrating saved device passwords from `vault.enc` on startup when enabled, in `standalone/internal/web/router.go` and `standalone/internal/web/auth.go`
- [X] T030 [US4] Update embedded Web UI in `standalone/webassets/index.html` to add the locked first-run browser setup screen AND the dedicated Liquid Glass Settings menu and view (`FR-024`: listening port, bind scope, TLS mode and certificate status, change Web UI login password, toggle/clear encrypted device password persistence per `FR-023`, and service version/status)
- [X] T031 [P] [US4] Add unit and integration tests for `DevicePasswordVault`, strict `.basebinary` verification, auth rate limiting, settings endpoints, and full-parity route contracts in `standalone/internal/crypto/vault_test.go`, `standalone/internal/firmware/firmware_test.go`, and `standalone/internal/web/router_test.go`

**Checkpoint**: Headless standalone service achieves full desktop Web UI parity with opt-in encrypted device password storage and strict security hygiene.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Documentation, full cross-platform build/test verification, quickstart validation, and repository hygiene checks.

- [X] T032 [P] Update `README.md`, `docs/USER_MANUAL.md`, and `CHANGELOG.md` with standalone native service and Docker Compose deployment guides (host vs. bridge networking), ensuring zero personal info, zero emojis, and zero em-dashes
- [X] T033 Run full verification suite (`cd standalone && go test -race ./...`, cross-compile all 5 targets via `Scripts/build-standalone.sh`, `docker build -f docker/Dockerfile .`, and existing `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test`)
- [X] T034 Validate all 4 scenarios in `specs/003-cross-platform-standalone-service/quickstart.md` and run secret, emoji, and em-dash hygiene audit across all new and modified files

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies; start immediately.
- **Foundational (Phase 2)**: Depends on Phase 1; blocks all user story phases.
- **User Story 1 (Phase 3, P1)**: Depends on Phase 2. No dependency on US2, US3, or US4.
- **User Story 2 (Phase 4, P1)**: Depends on Phase 2 (shares `main.go` entrypoint with US1).
- **User Story 3 (Phase 5, P2)**: Depends on Phase 2 (`server.go` / `config.go`); Docker files (`T021`-`T023`) can run in parallel with US1/US2.
- **User Story 4 (Phase 6, P2)**: Depends on Phase 2 and integrates routes into `standalone/internal/web/` from US3.
- **Polish (Phase 7)**: Depends on Phases 3 through 6.

### Parallel Opportunities

- Phase 1: `T002` and `T003` run in parallel after `T001`.
- Phase 2: `T005`, `T006`, `T007`, and `T008` run in parallel after `T004`.
- Phase 3: `T010` and `T013` run in parallel where unblocked.
- Phase 4: `T014`, `T015`, `T016`, `T017`, and `T019` target distinct platform files and run in parallel.
- Phase 5: `T020`, `T021`, `T022`, and `T023` run in parallel.
- Phase 6: `T025`, `T026`, `T027`, and `T030` run in parallel.

### Parallel Example: Phase 4 (Native OS Service Adapters)

```text
Task: "T015 [P] [US2] Implement Linux systemd service adapter in standalone/internal/service/manager_linux.go"
Task: "T016 [P] [US2] Implement macOS launchd service adapter in standalone/internal/service/manager_darwin.go"
Task: "T017 [P] [US2] Implement Windows SCM adapter in standalone/internal/service/manager_windows.go"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1 (Setup) and Phase 2 (Foundational).
2. Complete Phase 3 (User Story 1: interactive first-run setup helper with port probe and masked password prompt).
3. **Stop and Validate**: Run `standalone/internal/setup/wizard_test.go` and test port conflict handling locally.

### Incremental Delivery

1. Setup + Foundational -> Core Go standalone foundation ready.
2. User Story 1 -> Interactive first-run helper validated (MVP).
3. User Story 2 -> Native compiled binaries and OS service adapters across Linux, macOS, Windows.
4. User Story 3 -> Multi-arch Docker image, Compose file, locked browser setup mode, and `ghcr.io` workflow.
5. User Story 4 -> Full desktop Web UI parity, opt-in AES-256-GCM device password vault, strict `.basebinary` verification, and mDNS discovery.
6. Polish -> Documentation, full test/build verification, and quickstart audit.

---

## Notes

- Zero emojis and zero em-dashes (`\u2014`) in any code, UI text, CLI output, or documentation.
- Existing `Tarmac.app` macOS Swift/SwiftUI codebase (`Package.swift`, `Sources/`, `Tests/`) must remain untouched and passing.
- Never commit personal info, passwords, device names, IPs, or local untracked files (`AirPort Utility.app/`, `Screenshots/`, `crash-report`, `build/`).
