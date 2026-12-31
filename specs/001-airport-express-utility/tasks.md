---

description: "Task list for AirPort Express & AirPort Utility Replacement"
---

# Tasks: AirPort Express & AirPort Utility Replacement

**Input**: Design documents from `/specs/001-airport-express-utility/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/airport-core-api.md](contracts/airport-core-api.md), [contracts/web-ui-api.md](contracts/web-ui-api.md), [quickstart.md](quickstart.md)

**Tests**: Deterministic unit, safety, backup, logging, and security tests are included because the project constitution requires verified protocol/serialization logic and explicit safety guards.

**Organization**: Tasks are grouped by user story in delivery order so Phase 1 (`AirPortCore` + native macOS Liquid Glass app) completes all shared services before Phase 2 (`AirPortWebServer` cross-platform HTTPS Web UI) wires them into REST routes.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`US1`–`US7`); omitted for Setup, Foundational, and Polish phases
- Every task includes exact repository file paths

## Path Conventions

- **Swift Package Manifest**: `Package.swift` at repository root
- **Shared Core**: `Sources/AirPortCore/`
- **Phase 1 Native macOS Liquid Glass App**: `Sources/AirPortExpressApp/`
- **Phase 2 Cross-Platform HTTPS Web UI**: `Sources/AirPortWebServer/`
- **Optional CLI**: `Sources/AirPortCLI/`
- **Tests**: `Tests/AirPortCoreTests/` and `Tests/AirPortWebServerTests/`
- **Packaging Scripts**: `Scripts/`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Initialize the Swift 6.4 multi-target package workspace, packaging helper, and sanitized fixtures

- [X] T001 Create Swift Package Manager manifest defining Swift 6.4 targets `AirPortCore`, `AirPortExpressApp` (macOS 26+), `AirPortWebServer`, `AirPortCLI`, `AirPortCoreTests`, and `AirPortWebServerTests` with zero private Apple frameworks in `Package.swift`
- [X] T002 Create source and test directory layout under `Sources/AirPortCore/`, `Sources/AirPortExpressApp/`, `Sources/AirPortWebServer/`, `Sources/AirPortCLI/`, `Tests/AirPortCoreTests/`, and `Tests/AirPortWebServerTests/`
- [X] T003 [P] Create macOS Apple Silicon `.app` packaging script in `Scripts/bundle-macos-app.sh`
- [X] T004 [P] Create sanitized binary ACP and backup test fixtures (zero credentials) in `Tests/AirPortCoreTests/Fixtures/`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core protocol, safety, credential storage, and error-only logging infrastructure required before any user story begins

**CRITICAL**: No user story work can begin until this phase is complete

- [X] T005 [P] Implement `SecretValue` redaction wrapper and `UserFacingError` plain-language error catalog (zero emojis, actionable `nextStep`) in `Sources/AirPortCore/Models/Errors.swift`
- [X] T006 [P] Implement error-only `ErrorLogStore` with mandatory secret redaction, 14-day retention (`maxAgeDays = 14`), and 10 MB total storage cap (`maxTotalBytes = 10_485_760`) pruning in `Sources/AirPortCore/Logging/ErrorLogStore.swift`
- [X] T007 [P] Write unit tests for error-only policy, secret redaction, and 14-day/10 MB pruning in `Tests/AirPortCoreTests/LoggingTests/ErrorLogStoreTests.swift`
- [X] T008 [P] Implement `CredentialStore` protocol and session-only `InMemoryCredentialStore` in `Sources/AirPortCore/Storage/CredentialStore.swift`
- [X] T009 [P] Implement macOS `KeychainCredentialStore` (`Security.framework`, opt-in per device) in `Sources/AirPortCore/Storage/KeychainCredentialStore.swift`
- [X] T010 Implement clean-room ACP binary packet framing (`acpp` header, version, command IDs, lengths) in `Sources/AirPortCore/Protocol/ACP/ACPPacket.swift`
- [X] T011 Implement clean-room ACP session authentication and key-derived payload crypto in `Sources/AirPortCore/Protocol/ACP/ACPCrypto.swift`
- [X] T012 Implement ACP 4-character typed property dictionary encoder/decoder and TCP port 5009 `ACPClient` in `Sources/AirPortCore/Protocol/ACP/ACPPropertyCodec.swift` and `Sources/AirPortCore/Protocol/ACP/ACPClient.swift`
- [X] T013 [P] Write deterministic ACP framing, crypto, property codec, and unsupported legacy pre-7.x 802.11g model detection tests against sanitized fixtures in `Tests/AirPortCoreTests/ProtocolTests/ACPProtocolTests.swift`
- [X] T014 Implement `SafetyGuard` (field-level diff preview, self-lockout detection, single-use short-lived confirmation tokens, snapshot version conflict check) in `Sources/AirPortCore/Safety/SafetyGuard.swift` and unit tests (including concurrent-edit snapshot version conflict rejection) in `Tests/AirPortCoreTests/SafetyTests/SafetyGuardTests.swift`

**Checkpoint**: Shared core foundation ready; user story implementation can begin

---

## Phase 3: User Story 1 - Discover, Connect, and Inspect AirPort Express Devices (Priority: P1) - MVP

**Goal**: Automatically discover AirPort base stations (including AirPort Express A1392), allow direct IP "Configure Other" connection, and inspect health, topology, warnings, and clients strictly read-only

**Independent Test**: Launch the macOS app on a network with an online AirPort Express A1392, verify automatic discovery and direct IP connection with authentication, and confirm summary, topology, warnings, and client details display accurately with zero writes to the device

### Implementation for User Story 1

- [X] T015 [P] [US1] Create `AirPortBaseStation` (`name` 1-63 chars, normalized MAC `XX:XX:XX:XX:XX:XX`, `ConnectionPath`, `HealthStatus`), `DeviceCapabilityProfile`, `DeviceWarning`, and `ConnectedClient` models in `Sources/AirPortCore/Models/BaseStationModels.swift`
- [X] T016 [P] [US1] Implement `DiscoveryService` protocol and macOS `NetworkDiscoveryProvider` (`NWBrowser` for `_airport._tcp`, `_airplay._tcp`, `_raop._tcp`, plus direct IP "Configure Other" TCP 5009 resolution) in `Sources/AirPortCore/Discovery/NetworkDiscoveryProvider.swift`
- [X] T017 [US1] Implement read-only device inspection and client/warning extraction service in `Sources/AirPortCore/Services/InspectionService.swift`
- [X] T018 [US1] Create native macOS Liquid Glass app entry point (`NavigationSplitView`, `GlassEffectContainer`, `.glassEffect(.regular.interactive())`, SF Symbols only, zero emojis) in `Sources/AirPortExpressApp/App/AirPortExpressApp.swift`
- [X] T019 [US1] Implement observable `AppViewModel` managing live discovery stream, read-only sessions, and friendly error state in `Sources/AirPortExpressApp/ViewModels/AppViewModel.swift`
- [X] T020 [P] [US1] Build device inventory sidebar and network topology overview view in `Sources/AirPortExpressApp/Views/Topology/TopologyView.swift`
- [X] T021 [P] [US1] Build read-only device summary, active warnings, and connected clients view in `Sources/AirPortExpressApp/Views/Topology/DeviceSummaryView.swift`
- [X] T022 [P] [US1] Build "Configure Other" direct IP connection sheet (IP/hostname, password, opt-in "Remember in Keychain" defaulting to unchecked) in `Sources/AirPortExpressApp/Views/Topology/ConfigureOtherSheet.swift`

**Checkpoint**: User Story 1 is independently functional as a read-only discovery and inspection MVP

---

## Phase 4: User Story 2 - Configure AirPlay and AirPlay 2 Audio Settings on AirPort Express (Priority: P1)

**Goal**: Inspect, edit, confirm, and persist AirPlay / AirPlay 2 settings on AirPort Express (enable/disable, speaker name, password, AirPlay over WAN) with HomeKit-managed state detection

**Independent Test**: Connect to an AirPort Express A1392, open AirPlay settings, edit speaker name or password, review the diff confirmation sheet, confirm write, and verify the updated value persists after re-reading device configuration

### Implementation for User Story 2

- [X] T023 [P] [US2] Create `AirPlayConfiguration` (`speakerName` 1-63 chars non-empty when enabled, write-only `SecretValue`, `clearPassword` flag, `allowOverWAN`, `isHomeKitManaged`) and `AirPlayEndpointDiagnostics` models in `Sources/AirPortCore/Models/AirPlayModels.swift`
- [X] T024 [US2] Implement `AirPlayService` mapping ACP AirPlay properties and HomeKit-managed AirPlay 2 state detection in `Sources/AirPortCore/Services/AirPlayService.swift`
- [X] T025 [P] [US2] Write unit tests for AirPlay ACP property encoding/decoding and HomeKit-managed detection in `Tests/AirPortCoreTests/ProtocolTests/AirPlayCodecTests.swift`
- [X] T026 [P] [US2] Build reusable Liquid Glass `ConfirmationSheet` displaying field-level diffs, impact warnings, and explicit confirmation button in `Sources/AirPortExpressApp/Views/Components/ConfirmationSheet.swift`
- [X] T027 [US2] Build straightforward AirPlay & AirPlay 2 settings view (enable toggle, speaker name, password set/verify/clear, AirPlay over WAN, HomeKit management notice) in `Sources/AirPortExpressApp/Views/AirPlay/AirPlaySettingsView.swift`
- [X] T028 [US2] Wire AirPlay view into `AppViewModel` with read-only load, staged diff preview, confirmed write, and verified re-read in `Sources/AirPortExpressApp/ViewModels/AppViewModel.swift`

**Checkpoint**: User Stories 1 and 2 deliver the core AirPort Express A1392 AirPlay 2 management workflow

---

## Phase 5: User Story 3 - Configure Core AirPort Express Base Station, Wireless, Internet, and Network Settings (Priority: P2)

**Goal**: Provide straightforward, validated configuration for Base Station, Internet, Wireless (including Wi-Fi Off and Join/Client Mode), and Network (including Bridge Mode) with self-lockout warnings

**Independent Test**: Open each core configuration tab on an AirPort Express, stage an edit (such as Wi-Fi Off + Bridge Mode), verify validation and self-lockout warnings in the confirmation sheet, and confirm clean apply or cancel

### Implementation for User Story 3

- [X] T029 [P] [US3] Create `BaseStationConfiguration`, `InternetConfiguration`, `WirelessConfiguration` (`networkMode`: create, extend, joinClient, off; WPA2 passphrase 8-63 chars), and `NetworkConfiguration` (`routerMode`: dhcpAndNAT, dhcpOnly, bridgeMode) models in `Sources/AirPortCore/Models/ConfigurationModels.swift`
- [X] T030 [US3] Implement `ConfigurationService` for reading, validating, staging, self-lockout checking, and applying Base Station/Internet/Wireless/Network changes in `Sources/AirPortCore/Services/ConfigurationService.swift`
- [X] T031 [P] [US3] Write unit tests for IPv4/IPv6/WPA2 validation and Wi-Fi Off + Bridge Mode self-lockout detection in `Tests/AirPortCoreTests/SafetyTests/ConfigurationValidationTests.swift`
- [X] T032 [P] [US3] Build Base Station settings view (name, password, setup over WAN, time/NTP, diagnostics, opt-in Keychain toggle) in `Sources/AirPortExpressApp/Views/Configuration/BaseStationSettingsView.swift`
- [X] T033 [P] [US3] Build Internet settings view (DHCP/Static/PPPoE, IPv4, DNS, IPv6) with plain-language inline guidance in `Sources/AirPortExpressApp/Views/Configuration/InternetSettingsView.swift`
- [X] T034 [P] [US3] Build Wireless settings view (Join/Off/Create/Extend modes, SSID, security, guest network, channels/5 GHz options) in `Sources/AirPortExpressApp/Views/Configuration/WirelessSettingsView.swift`
- [X] T035 [P] [US3] Build Network settings view (Bridge Mode, DHCP Only, DHCP and NAT, DHCP range, reservations, port mappings, access control) in `Sources/AirPortExpressApp/Views/Configuration/NetworkSettingsView.swift`
- [X] T036 [US3] Integrate all four core configuration tabs into the macOS detail workspace with shared diff/confirmation flow in `Sources/AirPortExpressApp/Views/Topology/DeviceDetailContainerView.swift`

**Checkpoint**: Full core AirPort Express configuration is complete in the native macOS app

---

## Phase 6: User Story 5 - Maintenance, Dual-Format Backups, Isolated Firmware, and Full Parity (Priority: P3 - Phase 1 macOS)

**Goal**: Provide bidirectional `.baseconfig` and native `.apxconfig` backups, authenticated password viewing, restart/factory reset, model-gated USB Printer/WPS/Disks tabs, background monitoring, and an isolated Firmware Maintenance area

**Independent Test**: Export and selectively re-import both `.baseconfig` and `.apxconfig` backups, verify model-gated auxiliary tabs render accurately, confirm isolated Firmware Maintenance requires model/checksum verification and explicit bricking acknowledgement

### Implementation for User Story 5

- [X] T037 [P] [US5] Create `AuxiliaryHardwareConfiguration`, `ConfigurationBackup` (`.baseconfig` and `.apxconfig`), and `FirmwarePackage` / `FirmwareVerificationResult` models in `Sources/AirPortCore/Models/MaintenanceModels.swift`
- [X] T038 [US5] Implement `BackupService` supporting bidirectional `.baseconfig` (Apple plist) and native full-fidelity `.apxconfig` (JSON preserving Advanced Options) with full and selective import in `Sources/AirPortCore/Services/BackupService.swift`
- [X] T039 [P] [US5] Write round-trip and selective-import tests for `.baseconfig` and `.apxconfig` in `Tests/AirPortCoreTests/BackupTests/BackupServiceTests.swift`
- [X] T040 [US5] Implement `FirmwareService` supporting local `.basebinary` files, optional Apple catalog lookup, hardware model ID match, SHA-256 integrity verification, and confirmation-gated flashing in `Sources/AirPortCore/Services/FirmwareService.swift`
- [X] T041 [P] [US5] Build isolated `FirmwareMaintenanceView` (visually separated area, prominent bricking/power-loss warnings, backup reminder, verification summary, explicit acknowledgement) in `Sources/AirPortExpressApp/Views/Firmware/FirmwareMaintenanceView.swift`
- [X] T042 [P] [US5] Build model-gated Auxiliary Hardware view (USB Printer/WPS on Express; Disks/File Sharing on Extreme/Time Capsule) in `Sources/AirPortExpressApp/Views/Configuration/AuxiliaryHardwareView.swift`
- [X] T043 [US5] Wire Export/Import Backup sheets, authenticated Show Password / Equivalent Network Password, Restart, and Factory Restore confirmation flows in `Sources/AirPortExpressApp/Views/Components/MaintenanceActionsView.swift`
- [X] T044 [US5] Implement optional background problem monitor (amber status / offline alerts with user preferences) in `Sources/AirPortExpressApp/App/BackgroundMonitor.swift`

**Checkpoint**: Full 1:1 AirPort Utility parity and isolated Firmware Maintenance are complete

---

## Phase 7: User Story 6 - User-Friendly Error Handling and Self-Maintaining Backend Error Logging (Priority: P3 - Phase 1 macOS)

**Goal**: Ensure every frontend error is concise, plain-language, actionable, and emoji-free while backend logging persists error events only, redacts all secrets, and automatically cleans itself up

**Independent Test**: Trigger wrong-password and unreachable-IP failures; confirm friendly UI banner with no stack trace or emojis, confirm zero routine info logs exist, confirm secrets are redacted, and confirm 14-day/10 MB pruning runs on schedule

### Implementation for User Story 6

- [X] T045 [P] [US6] Build reusable plain-language, emoji-free `ErrorBannerView` displaying `userTitle`, `userMessage`, and `nextStep` (zero raw codes or stack traces) in `Sources/AirPortExpressApp/Views/Components/ErrorBannerView.swift`
- [X] T046 [US6] Wire startup + periodic background log cleanup timer (`ErrorLogStore.pruneIfNeeded()`) and error-only recording hooks across `AirPortExpressApp` and `AirPortWebServer` in `Sources/AirPortCore/Logging/LogCleanupScheduler.swift`
- [X] T047 [P] [US6] Add end-to-end error handling tests verifying zero routine info logs, zero plaintext secrets on wrong-password/timeout failures, and bounded disk usage in `Tests/AirPortCoreTests/LoggingTests/ErrorHandlingIntegrationTests.swift`

**Checkpoint**: End-to-end error UX and bounded, redacted error-only logging are verified

---

## Phase 8: User Story 7 - Advanced AirPort Express Options (Power User Controls) (Priority: P3 - Phase 1 macOS)

**Goal**: Expose capabilities omitted from modern Apple AirPort Utility inside a clearly separated Advanced section so everyday screens remain uncluttered

**Independent Test**: Confirm standard screens hide advanced controls; open the Advanced section to view read-only AirPlay 2 diagnostics and raw properties, and verify confirmation + backup reminder before editing SNMP, remote syslog, LED behavior, radio tuning, Ethernet, or static routes

### Implementation for User Story 7

- [X] T048 [P] [US7] Create `AdvancedConfiguration` models (SNMP, remote syslog, status LED mode, wireless radio tuning [transmit power 10-100%], Ethernet speed/duplex, static routes, `RawPropertyEntry`) in `Sources/AirPortCore/Models/AdvancedModels.swift`
- [X] T049 [US7] Implement `AdvancedConfigurationService` (SNMP `syPR`, remote syslog, device log viewer, LED/radio/Ethernet/static-route codecs, and guarded raw property read/write) in `Sources/AirPortCore/Services/AdvancedConfigurationService.swift`
- [X] T050 [US7] Build isolated `AdvancedOptionsView` (hidden behind dedicated Advanced navigation entry, plain-language impact notes, confirmation + backup reminder before raw edits) in `Sources/AirPortExpressApp/Views/Advanced/AdvancedOptionsView.swift`
- [X] T051 [P] [US7] Build read-only `AirPlayDiagnosticsView` showing live `_airplay._tcp` / `_raop._tcp` speaker name, reachability, protocol/firmware info, and access state in `Sources/AirPortExpressApp/Views/Advanced/AirPlayDiagnosticsView.swift`

**Checkpoint**: All Phase 1 macOS services and views (including Advanced Options and AirPlay 2 diagnostics) are complete

---

## Phase 9: User Story 4 - Cross-Platform and Network Access via Password-Protected HTTPS Web UI (Priority: P2 - Phase 2 Delivery)

**Goal**: Deliver cross-platform LAN management on macOS, Linux, and Windows through an optional password-protected HTTPS Web UI reusing all completed `AirPortCore` services from Phases 2-8

**Independent Test**: Start `AirPortWebServer`, confirm unauthenticated requests return `401 Unauthorized`, verify HTTPS default, `409 Conflict` on stale concurrent edits, and `429` rate limiting on repeated failed sign-ins, then sign in from a browser and inspect/configure an AirPort Express

### Implementation for User Story 4

- [X] T052 [P] [US4] Implement cross-platform mDNS discovery adapter for Linux and Windows in `Sources/AirPortCore/Discovery/CrossPlatformDiscoveryProvider.swift`
- [X] T053 [P] [US4] Implement Linux Secret Service and Windows Credential Manager adapters for `CredentialStore` in `Sources/AirPortCore/Storage/CrossPlatformCredentialStore.swift`
- [X] T054 [P] [US4] Implement Web UI password hashing, `WebSession` cookie manager (`HttpOnly; SameSite=Strict; Secure`), idle expiration, and per-IP sliding-window `RateLimiter` (`429`) in `Sources/AirPortWebServer/Auth/WebAuthManager.swift`
- [X] T055 [P] [US4] Implement local HTTPS default with auto-generated self-signed or user-supplied TLS certificate loader and explicit `--allow-http` override in `Sources/AirPortWebServer/TLS/TLSConfigurationProvider.swift`
- [X] T056 [US4] Implement HTTP/TLS server and REST route handlers matching `contracts/web-ui-api.md` (including `confirmationToken` enforcement, `409 Conflict` stale-snapshot handling, and standard plain-language error envelope) in `Sources/AirPortWebServer/Server/AirPortWebServer.swift` and `Sources/AirPortWebServer/Routes/DeviceRoutes.swift`
- [X] T057 [US4] Build clean, uncluttered, professional, zero-emoji browser frontend (sign-in, topology, AirPlay 2, core config, Advanced, isolated Firmware) in `Sources/AirPortWebServer/StaticWebUI/`
- [X] T058 [P] [US4] Write integration tests verifying `401` unauthenticated rejection, HTTPS default, session expiry, `409 Conflict` concurrent-edit response, and `429` brute-force rate limiting in `Tests/AirPortWebServerTests/WebServerSecurityTests.swift`
- [X] T059 [P] [US4] Implement optional headless CLI launcher (`AirPortCLI`) supporting discovery, read-only status, and starting `AirPortWebServer` in `Sources/AirPortCLI/main.swift`
- [X] T060 [US4] Add optional Web UI server toggle and password setup controls inside macOS app Preferences in `Sources/AirPortExpressApp/Views/Configuration/AppPreferencesView.swift`

**Checkpoint**: Cross-platform password-protected HTTPS Web UI is independently runnable and verified

---

## Phase 10: Polish & Cross-Cutting Concerns

**Purpose**: Final audits, packaging verification, live read-only validation, and documentation readiness

- [X] T061 [P] Run automated zero-emoji audit across all `Sources/` UI strings, error messages, Web UI assets, and docs, and fix any violations
- [X] T062 [P] Verify `Scripts/bundle-macos-app.sh` produces a clean ARM64 macOS `.app` bundle with zero private framework links (`otool -L` verification)
- [X] T063 Execute full `specs/001-airport-express-utility/quickstart.md` validation (including read-only live check against `Living Room Base Station` / `10.0.1.1`)
- [X] T064 Update `README.md` with build/run instructions and prepare outline for the post-serviceable User Manual in `docs/USER_MANUAL.md`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - start immediately
- **Foundational (Phase 2)**: Depends on Phase 1 - blocks all user stories
- **US1 (Phase 3, P1 - MVP)** and **US2 (Phase 4, P1)**: Depend on Phase 2; US2 integrates confirmation sheet and `AppViewModel` from US1
- **US3 (Phase 5, P2)**: Depends on Phase 2 and US1 detail container/confirmation flow
- **US5 (Phase 6, P3)**: Depends on Phase 2 (`SafetyGuard`, `ACPClient`) and US1 shell
- **US6 (Phase 7, P3)**: Depends on Phase 2 (`ErrorLogStore`, `UserFacingError`)
- **US7 (Phase 8, P3)**: Depends on Phase 2 and US1 shell; integrates with US5 `.apxconfig` backup
- **US4 (Phase 9, P2 - Phase 2 Delivery)**: Depends on `AirPortCore` services completed in Phases 2–8 (`BackupService`, `FirmwareService`, `AdvancedConfigurationService`)
- **Polish (Phase 10)**: Depends on all desired phases being complete

### Parallel Opportunities

- Phase 1: `T003`, `T004` can run in parallel after `T001`–`T002`
- Phase 2: `T005`, `T006`, `T007`, `T008`, `T009`, `T013` can run in parallel alongside sequential ACP work (`T010` → `T011` → `T012`)
- Phase 3 (US1): `T015`, `T016` in parallel; `T020`, `T021`, `T022` in parallel after `T018`–`T019`
- Phase 4 (US2): `T023`, `T025`, `T026` in parallel
- Phase 5 (US3): `T031`, `T032`, `T033`, `T034`, `T035` in parallel after `T029`–`T030`
- Phase 6 (US5): `T037`, `T039`, `T041`, `T042` in parallel
- Phase 8 (US7): `T048`, `T051` in parallel
- Phase 9 (US4): `T052`, `T053`, `T054`, `T055`, `T058`, `T059` in parallel
- Phase 10: `T061`, `T062` in parallel

---

## Implementation Strategy

### MVP First (Immediate A1392 AirPlay 2 Utility)
1. Complete Phase 1: Setup (`T001`–`T004`)
2. Complete Phase 2: Foundational (`T005`–`T014`)
3. Complete Phase 3: US1 Discovery & Read-Only Inspection (`T015`–`T022`)
4. Complete Phase 4: US2 AirPlay & AirPlay 2 Configuration (`T023`–`T028`)
5. **STOP and VALIDATE** against `Living Room Base Station` (`10.0.1.1`)

### Phase 1 Full macOS Release
- Add Phase 5 (US3 Core Config), Phase 6 (US5 Parity, Backups & Isolated Firmware), Phase 7 (US6 Error UX & Logging Scheduler), and Phase 8 (US7 Advanced Options)

### Phase 2 Cross-Platform Network Release
- Add Phase 9 (US4 Password-Protected HTTPS Web UI for macOS, Linux, and Windows) and Phase 10 (Polish & Audits)
