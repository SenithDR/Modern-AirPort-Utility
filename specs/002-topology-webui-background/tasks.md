# Tasks: Visual Network Layout, Embedded Web UI, Custom TLS Certificates, and Background Mode

**Input**: Design documents from `/specs/002-topology-webui-background/`

**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `contracts/embedded-webui-and-runtime.md`, `quickstart.md`

**Tests**: Unit tests are included for topology derivation, port validation, TLS certificate validation, and Web UI background gating.

**Organization**: Tasks are grouped by user story to enable independent implementation and verification.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Maps to user stories in `spec.md` (`US1`, `US2`, `US3`, `US4`)
- Exact file paths are included in every task description.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Extract the reusable `AirPortWebCore` library target so `Tarmac.app` stays a single self-contained binary while sharing code with `AirPortWebServer` CLI and tests.

- [ ] T001 Extract `Auth/`, `Routes/`, `Server/AirPortWebServer.swift`, `StaticWebUI/`, and `TLS/` from `Sources/AirPortWebServer/` into `Sources/AirPortWebCore/` and declare `AirPortWebCore` library target in `Package.swift` (added as dependency of `AirPortExpressApp`, `AirPortWebServer`, and `AirPortWebServerTests`).
- [ ] T002 Update `Sources/AirPortWebServer/main.swift` to import `AirPortWebCore` and keep the standalone CLI executable compiling cleanly with default port `3232` support.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Shared error codes and credential storage support required by US2, US3, and US4.

- [ ] T003 [P] Add Web UI and TLS `UserFacingError` factory helpers (`WEBUI_PORT_IN_USE`, `WEBUI_PASSWORD_REQUIRED`, `TLS_FILE_MISSING`, `TLS_INVALID_FORMAT`, `TLS_INVALID_PASSPHRASE`, `TLS_KEY_MISMATCH`, `TLS_CERTIFICATE_EXPIRED`) in `Sources/AirPortCore/Models/UserFacingError.swift`.
- [ ] T004 [P] Add `.webUIAdmin` credential kind (stored under service `com.tarmac.utility.webui`) in `Sources/AirPortCore/Storage/CredentialStore.swift` without logging plaintext secrets.

**Checkpoint**: Foundation ready. User stories can now be implemented independently.

---

## Phase 3: User Story 1 - On-Demand Visual Network Layout (Priority: P1) MVP

**Goal**: Provide a separate standalone visual Network Layout window opened on demand via button or `Cmd+L`, showing the upstream Internet node, wired Ethernet (solid) vs. wireless (dashed) links, status badges, AirPlay speaker names, click popover, and empty state.

**Independent Test**: Click **Network Layout** with 0, 1, or multiple discovered devices; verify wired vs. wireless links, status badges, AirPlay names, and that clicking **Open in Main Window** selects the device and focuses the main window.

- [ ] T005 [P] [US1] Create `NetworkTopologyNode`, `NetworkTopologyLink`, `TopologyHealthStatus`, `TopologyLinkMedium`, and deterministic derivation helper in `Sources/AirPortCore/Models/NetworkTopologyModels.swift`.
- [ ] T006 [P] [US1] Add unit tests for topology derivation (wired vs. wireless, warnings, AirPlay speaker names, empty state) in `Tests/AirPortCoreTests/TopologyTests/NetworkTopologyTests.swift`.
- [ ] T007 [US1] Implement `NetworkLayoutView` (Liquid Glass topology canvas, upstream Internet node, solid Ethernet vs. dashed wireless lines, emoji-free status badges, clickable summary popover with **Open in Main Window**, and empty state with **Refresh** / **Configure Other...**) in `Sources/AirPortExpressApp/Views/Topology/NetworkLayoutView.swift`.
- [ ] T008 [US1] Add standalone `Window("Network Layout", id: "network-layout")` scene and `Cmd+L` menu command in `Sources/AirPortExpressApp/App/AirPortExpressApp.swift`, connecting node selection back to `AppViewModel.selectedDeviceID`.
- [ ] T009 [US1] Add an on-demand **Network Layout** button (opening the standalone window via `@Environment(\.openWindow)`) in `Sources/AirPortExpressApp/Views/Topology/TopologyView.swift`.

**Checkpoint**: User Story 1 is complete and independently testable as the MVP.

---

## Phase 4: User Story 2 - Self-Contained Embedded Web UI in macOS App Settings (Priority: P1)

**Goal**: Run the password-protected HTTPS Web UI directly inside `Tarmac.app` on default port `3232` (`0.0.0.0` by default, optional `127.0.0.1` localhost-only toggle), with plain-language port-conflict handling (`1024...65535`), start/stop controls, live status, and copy/open URL actions in Settings.

**Independent Test**: Open Settings, set a Web UI password, start on port `3232`, open `https://<ip>:3232` in a browser; occupy port `3232`, verify clear conflict error, switch to `3233`, and verify clean startup.

- [ ] T010 [P] [US2] Implement clean-room pure-Swift X.509 v3 DER self-signed certificate generator using `CryptoKit` (`P256.Signing.PrivateKey`, CN `"Tarmac Local Web UI"`, SANs for `localhost`, `127.0.0.1`, local hostname/LAN IP) in `Sources/AirPortWebCore/TLS/SelfSignedCertificateGenerator.swift`.
- [ ] T011 [P] [US2] Add `TLSCertificateMode`, `TLSCertificateProfile`, `TLSCertificateValidationState`, and `ValidatedTLSIdentity` types plus `loadOrCreateAutomaticIdentity()` in `Sources/AirPortWebCore/TLS/TLSCertificateManager.swift` (macOS Keychain persistence under `com.tarmac.utility.webui.tls`).
- [ ] T012 [US2] Implement `EmbeddedHTTPSServer` (`NWListener` + `NWProtocolTLS` bridging HTTP/1.1 requests to `WebRequestRouter`, port validation `1024...65535`, `EADDRINUSE` conflict mapping to `WEBUI_PORT_IN_USE`, live device sync, clean stop) in `Sources/AirPortWebCore/Server/EmbeddedHTTPSServer.swift`.
- [ ] T013 [US2] Add `EmbeddedWebUISettings` persistence, Keychain password management, start/stop/restart lifecycle, LAN IP URL resolution, and device sync into `Sources/AirPortExpressApp/ViewModels/AppViewModel.swift`.
- [ ] T014 [US2] Replace the CLI-only Web UI section in `Sources/AirPortExpressApp/Views/Configuration/AppPreferencesView.swift` with live embedded Web UI controls: Enable toggle, Start/Stop button, live status badge, Port field (default `3232`), **Restrict access to this Mac only** toggle, Password input/update, and Copy/Open URL buttons.
- [ ] T015 [P] [US2] Add unit tests for HTTP request parsing, port range validation, missing password guard, and `EADDRINUSE` conflict reporting in `Tests/AirPortWebServerTests/EmbeddedWebServerTests.swift`.

**Checkpoint**: User Story 2 runs completely self-contained inside `Tarmac.app` with no external helpers.

---

## Phase 5: User Story 3 - Custom TLS Certificate Selection in UI (Priority: P2)

**Goal**: Let users choose between Automatic Self-Signed, Custom PEM Pair (`.crt`/`.pem` + `.key`/`.pem`), and Custom PKCS#12 Bundle (`.p12`/`.pfx` with optional passphrase) in Settings, validating format, expiration, and key matching before activation, displaying subject/CN and expiration date, and supporting one-click revert.

**Independent Test**: Reject a mismatched/corrupted PEM pair and wrong-passphrase PKCS#12 with clear errors while preserving the active cert; activate a valid PEM pair and PKCS#12 bundle and confirm metadata display and clean revert to automatic self-signed.

- [ ] T016 [US3] Implement `validatePEMPair(certificateURL:privateKeyURL:)` and `validatePKCS12(bundleURL:passphrase:)` (checking readability, format, key match, expiration, subject summary, and never logging private keys or passphrases) in `Sources/AirPortWebCore/TLS/TLSCertificateManager.swift`.
- [ ] T017 [P] [US3] Add unit tests covering valid PEM/PKCS#12 acceptance, mismatched key rejection, malformed file rejection, wrong passphrase rejection, expired cert rejection, and secret redaction in `Tests/AirPortWebServerTests/TLSCertificateManagerTests.swift`.
- [ ] T018 [US3] Wire custom TLS profile persistence, validation, safe fallback on missing/invalid files, redacted error logging, and revert-to-automatic reload in `Sources/AirPortExpressApp/ViewModels/AppViewModel.swift`.
- [ ] T019 [US3] Add TLS Certificate picker UI (Automatic Self-Signed / Custom PEM Pair / Custom PKCS#12 Bundle, native `NSOpenPanel` selectors, optional passphrase field, subject/CN + expiration metadata display, validation status, and **Revert to Automatic** button) in `Sources/AirPortExpressApp/Views/Configuration/AppPreferencesView.swift`.

**Checkpoint**: User Story 3 validates and activates custom PEM and PKCS#12 certificates cleanly.

---

## Phase 6: User Story 4 - Background Process, Auto-Start at Login, Single Instance, and Menu Bar Controls (Priority: P2)

**Goal**: Support keeping Tarmac running in the background when the main window closes, launching automatically at login (open window vs. hidden), always hiding the Dock icon while in the background, enforcing single-instance activation on Spotlight/Applications/Finder reopen, and showing an optional menu bar icon - strictly gated on the embedded Web UI being enabled (`FR-023`).

**Independent Test**: Verify background/login controls are disabled when Web UI is off; enable Web UI + background + hidden login + menu bar icon; close window and confirm Dock hides while Web UI stays reachable; turn off menu bar icon, reopen from Spotlight, and confirm the existing single instance restores its main window; disable Web UI and confirm background state cleans up and login item unregisters.

- [ ] T020 [US4] Implement `BackgroundRuntimeController` (`@MainActor`, `NSApplicationDelegate`) handling `SMAppService.mainApp` register/unregister and approval status, `applicationShouldTerminateAfterLastWindowClosed`, `.accessory`/`.regular` Dock icon hiding, `DistributedNotificationCenter` single-instance reopen (`com.tarmac.utility.reopenMainWindow`), startup hidden visibility, and optional emoji-free `NSStatusItem` menu (status, Open Tarmac, Copy/Open URL, Start/Stop Web UI, Quit) in `Sources/AirPortExpressApp/App/BackgroundRuntimeController.swift`.
- [ ] T021 [US4] Attach `BackgroundRuntimeController` via `@NSApplicationDelegateAdaptor` in `Sources/AirPortExpressApp/App/AirPortExpressApp.swift` and coordinate window restoration and startup visibility.
- [ ] T022 [US4] Add `BackgroundRuntimeSettings` persistence and strict `FR-023` Web UI gating (turning off `webUIEnabled` disables background mode, hides menu bar icon, and calls `SMAppService.mainApp.unregister()`) in `Sources/AirPortExpressApp/ViewModels/AppViewModel.swift`.
- [ ] T023 [US4] Add the **Background Mode and Startup** section (Keep running in background, Start automatically at login, Startup visibility picker, Show menu bar icon in background toggle, disabled with explanatory note when Web UI is off, plus login approval status message) in `Sources/AirPortExpressApp/Views/Configuration/AppPreferencesView.swift`.
- [ ] T024 [P] [US4] Add unit tests verifying `BackgroundRuntimeSettings` gating invariant (`FR-023`: disabling Web UI clears background persistence and login-item state) in `Tests/AirPortCoreTests/SafetyTests/SafetyGuardTests.swift` or a dedicated `Tests/AirPortCoreTests/RuntimeTests/BackgroundRuntimeSettingsTests.swift`.

**Checkpoint**: All 4 user stories are complete and independently verified.

---

## Phase 7: Polish & Cross-Cutting Verification

**Purpose**: Final documentation, build/bundle verification, security/hygiene audit, and git push.

- [ ] T025 [P] Update `CHANGELOG.md` and `README.md` with Network Layout window, Embedded Web UI (default port `3232`), custom TLS certificate options, and gated Background Mode documentation (zero personal info, zero emojis, zero em-dashes).
- [ ] T026 Run `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` and `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer ./Scripts/bundle-macos-app.sh`; verify no private frameworks are linked and no separate `AirPortWebServer` helper exists inside `build/Tarmac.app/Contents/`.
- [ ] T027 Run hygiene check (zero emojis, zero em-dashes, zero personal info/secrets), commit all feature changes, and push to `origin/main`.

---

## Dependencies & Execution Order

### Phase Dependencies
- **Phase 1 (Setup)** -> **Phase 2 (Foundational)** -> **Phases 3-6 (User Stories)** -> **Phase 7 (Polish)**
- **US1 (Network Layout)** has no dependencies on US2, US3, or US4 and can be delivered first as the MVP.
- **US2 (Embedded Web UI)** depends on Phases 1-2.
- **US3 (Custom TLS)** extends US2's `TLSCertificateManager` and Settings UI.
- **US4 (Background Mode)** depends on US2's `webUIEnabled` gating state.

### Parallel Opportunities
- `T003` and `T004` can run in parallel.
- `T005` and `T006` can run in parallel inside US1.
- `T010`, `T011`, and `T015` can run in parallel inside US2.
- `T017` can run in parallel with `T018`/`T019` once `T016` defines the method signatures.
- `T024` can run in parallel with `T020`-`T023`.

### Implementation Strategy
1. Complete **Setup + Foundational** (`T001-T004`).
2. Deliver **US1** (`T005-T009`) as MVP, test independently.
3. Deliver **US2** (`T010-T015`), verify self-contained HTTPS on port `3232` + conflict recovery.
4. Deliver **US3** (`T016-T019`), verify PEM and PKCS#12 validation and revert.
5. Deliver **US4** (`T020-T024`), verify background lifecycle, single-instance Spotlight reopen, and Web UI gating.
6. Complete **Polish & Verification** (`T025-T027`).
