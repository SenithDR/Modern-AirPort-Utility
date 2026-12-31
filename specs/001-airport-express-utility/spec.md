# Feature Specification: AirPort Express & AirPort Utility Replacement

**Feature Branch**: `001-airport-express-utility`

**Created**: 2027-01-01

**Status**: Draft

**Input**: User description: "1. Search for all the features available in the airport utility. 2. Main focus for now is Airport Express config and AirPlay config. 3. I have an Airport Express 2 A1392 conntect and online at 30.128 ip. 4. Found exsting 2 projects on this a. https://github.com/jackhumphries/airport-utility b. https://github.com/tdsojohn/airport-express-tools 5. Try to make it support not only MacOs but also Linux and Windows maybe even as a password protected webui so itll work across the network. 6. When making the app avoid use of emojis and keep it 100% professional. Keep error messages on the front end user friendly while logging in the backend in detail for debugging. (clear them periodically to avoid taking space; log only errors); Follow-up: Not only the error messages must be user-friendly; the UI itself must be very user-friendly and straightforward, emoji-free, and professional.; Follow-up 2: Expose advanced AirPort Express features not shown in Apple AirPort Utility as Advanced Options; maintain a Git repository with main project descriptions; produce a User Manual once the app reaches a serviceable level."

## Clarifications

### Session 2027-01-01

- Q: For the first serviceable release, how should the native macOS Liquid Glass app and the cross-platform password-protected Web UI be prioritized? → A: Shared core + native macOS Liquid Glass app first, then add the cross-platform password-protected Web UI (macOS/Linux/Windows).
- Q: How should base station passwords be stored for reconnecting to known AirPort devices? → A: Optional per-device storage in the OS secure credential store (opt-in); otherwise kept in memory for the current session only.
- Q: What format should exported and imported configuration backup files support? → A: Bidirectional compatibility with Apple's `.baseconfig` format for export/import, plus a dedicated native export/import format that preserves Advanced Options and any settings unsupported by Apple's `.baseconfig`.
- Q: How should the Phase 2 password-protected Web UI handle encrypted network transport on the local network? → A: Local HTTPS by default (auto-generated or user-supplied certificate), with optional HTTP mode when behind a reverse proxy or localhost-only.
- Q: How should firmware updates and rollbacks be sourced when managing AirPort base stations? → A: Support both user-supplied local firmware files and optional online lookup of Apple's official firmware catalog (with model and integrity verification before flashing), isolated in a separate area with prominent safety warnings to prevent accidental bricking.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Discover, Connect, and Inspect AirPort Express Devices (Priority: P1)

A home network owner opens the utility to see all AirPort base stations on their local network—or connects directly to a known AirPort Express by its IP address (such as a 2nd-generation A1392 unit on a local subnet)—and inspects its current health, connectivity, firmware version, and active configuration without altering any device settings.

**Why this priority**: Reliable discovery, direct IP access, and safe read-only inspection are the foundation for every management workflow and immediately replace the monitoring role of Apple's retiring AirPort Utility.

**Independent Test**: Can be fully tested by launching the utility on a network with an online AirPort Express A1392, verifying automatic discovery and direct IP connection with base station authentication, and confirming that device summary, network topology, status indicators, and connected client information display accurately without modifying device state.

**Acceptance Scenarios**:

1. **Given** one or more AirPort base stations are online on the local network, **When** the user opens the utility, **Then** the application automatically discovers and lists each device with its name, model, IP address, firmware version, connection type (wired or wireless), and health status indicator.
2. **Given** an AirPort Express is reachable at a specific IP address (for example, on another subnet or when automatic discovery is unavailable), **When** the user chooses "Configure Other" and enters the IP address and base station password, **Then** the utility connects to the device and loads its full read-only configuration.
3. **Given** an AirPort base station has an active warning or fault condition (such as an amber status indicator, missing internet link, or configuration warning), **When** the user inspects the device, **Then** the utility clearly displays the warning badge and a plain-language explanation of each reported issue.

---

### User Story 2 - Configure AirPlay and AirPlay 2 Audio Settings on AirPort Express (Priority: P1)

A user who relies on AirPort Express hardware (specifically the 2nd-generation A1392) as AirPlay 2 audio receivers opens the AirPlay configuration panel to enable or disable AirPlay, set or rename the AirPlay speaker name, manage the AirPlay speaker password, toggle AirPlay over WAN, and clearly see whether AirPlay settings are currently managed by HomeKit.

**Why this priority**: Managing AirPort Express units as AirPlay 2 audio endpoints is the primary daily use case motivating this application.

**Independent Test**: Can be fully tested by connecting to an AirPort Express A1392, viewing its AirPlay configuration panel, modifying an AirPlay setting (such as speaker name or password), confirming the change, and verifying the updated value persists after re-reading device configuration.

**Acceptance Scenarios**:

1. **Given** an authenticated session with an AirPort Express, **When** the user opens the AirPlay settings section, **Then** the utility displays the current AirPlay enabled state, AirPlay speaker name, password protection status, and AirPlay over WAN toggle.
2. **Given** the user changes the AirPlay speaker name or password and confirms the update, **When** the configuration is applied, **Then** the utility prompts for explicit confirmation before writing, applies the change safely, and reflects the updated AirPlay configuration once the device finishes applying settings.
3. **Given** an AirPort Express (such as an A1392 on AirPlay 2 firmware) is paired as a HomeKit accessory, **When** the user views the AirPlay settings section, **Then** the utility clearly informs the user that AirPlay access settings are managed through Apple Home and avoids unsafe or conflicting overrides.

---

### User Story 3 - Configure Core AirPort Express Base Station, Wireless, Internet, and Network Settings (Priority: P2)

A user configures their AirPort Express beyond AirPlay—managing the Base Station identity and password, choosing how it connects to the network (joining an existing Wi-Fi network, disabling Wi-Fi for wired Ethernet-only AirPlay 2 operation, extending a network, or creating a network), configuring Internet addressing (DHCP, Static IP, PPPoE, IPv6), and selecting Network routing mode (Bridge Mode, DHCP Only, or DHCP and NAT).

**Why this priority**: AirPort Express devices used as AirPlay 2 receivers frequently require changing Wi-Fi credentials, switching between wired Ethernet (Wi-Fi Off / Bridge Mode) and wireless Client Mode, or updating static IP/DNS settings when home routers change.

**Independent Test**: Can be fully tested by opening each configuration section (Base Station, Internet, Wireless, Network) on an AirPort Express, editing a setting, reviewing a clear summary of pending changes, and confirming safe application or cancellation without unintended side effects.

**Acceptance Scenarios**:

1. **Given** an authenticated AirPort Express, **When** the user edits Base Station settings (device name, base station password, allow setup over WAN, time/NTP, or status LED/diagnostic preferences) and confirms, **Then** the utility validates all inputs, summarizes pending changes, requires explicit user confirmation, and applies the update cleanly.
2. **Given** a user wants to run an AirPort Express strictly as a wired AirPlay 2 audio receiver, **When** they set Wireless Network Mode to "Off" and Network Router Mode to "Off (Bridge Mode)", **Then** the utility validates the combination, warns if the change will disconnect the current management path, and applies the configuration upon confirmation.
3. **Given** a user wants to connect an AirPort Express wirelessly to a home router, **When** they select "Join a wireless network", specify the target network name and security credentials, and confirm, **Then** the utility updates the device configuration and reports whether the device successfully reconnected.

---

### User Story 4 - Cross-Platform and Network Access via Native Desktop and Password-Protected Web UI (Priority: P2)

A user manages their AirPort Express devices natively on macOS with a modern, Liquid Glass desktop experience, and can also manage the same devices from Linux, Windows, or any browser on the local network through an optional password-protected Web UI. Every surface is intuitive, straightforward, uncluttered, emoji-free, and professional so everyday users can manage their AirPort Express devices effortlessly.

**Why this priority**: While macOS Apple Silicon is the primary personal workstation, cross-platform support and a password-protected network Web UI ensure the utility remains accessible from Linux servers, Windows PCs, and other devices on the home network without requiring a Mac at every desk.

**Independent Test**: Can be fully tested by launching the native macOS application and verifying its Liquid Glass presentation, and separately starting the cross-platform Web UI, attempting unauthenticated access (verifying it is blocked), signing in with the configured password, and performing read/write AirPort Express inspection from a browser on macOS, Linux, or Windows.

**Acceptance Scenarios**:

1. **Given** the user opens the application on macOS, **When** they navigate device topology and configuration views, **Then** the interface renders with a native modern macOS Liquid Glass visual design, uses clear plain-language labels with logical grouping, and contains zero emojis in any label, status badge, button, or dialog.
2. **Given** the optional network Web UI is enabled on macOS, Linux, or Windows, **When** an unauthenticated browser navigates to the Web UI address, **Then** access to all device data and controls is blocked until the user authenticates with the Web UI access password.
3. **Given** an authenticated user accesses the Web UI from a browser on Linux, Windows, or another device on the local network, **When** they inspect or configure an AirPort Express, **Then** they have access to the same core AirPort Express and AirPlay configuration workflows in a straightforward, uncluttered, plain-language, emoji-free interface.

---

### User Story 5 - Maintenance, Configuration Backup/Restore, and Full AirPort Utility Parity (Priority: P3)

A user performs full AirPort Utility lifecycle and advanced network administration tasks: exporting and importing configuration profiles, restarting a base station, restoring factory defaults, managing firmware versions, configuring advanced Network options (DHCP reservations, port mapping, timed/MAC access control), and managing auxiliary hardware features (USB printer sharing, WPS printer setup, and disk file sharing on supported models).

**Why this priority**: Delivers complete 1:1 parity with Apple's AirPort Utility so users never need to fall back to the retired Apple app for maintenance, recovery, or non-Express AirPort models.

**Independent Test**: Can be fully tested by exporting a configuration profile from an AirPort Express, verifying the exported file can be inspected and re-imported (full or selective), triggering a confirmed restart, and verifying advanced Network/Printer/Disk tabs render appropriately for each base station model's capabilities.

**Acceptance Scenarios**:

1. **Given** a connected AirPort base station, **When** the user selects "Export Configuration File", **Then** the utility saves a portable configuration backup and confirms completion without exposing saved credentials in logs.
2. **Given** a user initiates a destructive or service-interrupting action (Restart Base Station, Restore Default Settings, or Firmware Update/Rollback), **When** the action is triggered, **Then** the utility displays a clear warning explaining the impact and requires explicit confirmation before proceeding.
3. **Given** a user connects to an AirPort Extreme or Time Capsule (or an AirPort Express with a USB printer), **When** they inspect the device, **Then** model-appropriate sections (such as Disks/File Sharing or USB Printer/WPS setup) are displayed while unsupported sections are hidden or clearly marked unavailable for that model.

---

### User Story 6 - User-Friendly Error Handling and Self-Maintaining Backend Error Logging (Priority: P3)

When an error occurs (such as an incorrect password, unreachable base station, timeout, or invalid configuration), the user sees a clear, plain-language, actionable message in the interface—never raw technical exceptions or emojis—while the backend records detailed diagnostic information exclusively for error events, with sensitive secrets redacted and old logs automatically cleaned up so disk usage stays bounded.

**Why this priority**: Ensures the application feels polished and trustworthy during daily use while remaining straightforward to debug when rare network or protocol failures occur.

**Independent Test**: Can be fully tested by triggering a wrong-password error and an unreachable-IP error, verifying the UI displays concise user-friendly messages without technical jargon or emojis, verifying the backend log file records detailed error context with passwords redacted, verifying successful operations do not generate log entries, and verifying automated cleanup enforces retention and size limits.

**Acceptance Scenarios**:

1. **Given** a user enters an incorrect base station password or unreachable IP address, **When** the connection attempt fails, **Then** the frontend displays a concise, plain-language error explaining what happened and what the user can do next, with no raw error codes, stack traces, or emojis.
2. **Given** an error occurs during discovery, authentication, or configuration writes, **When** the backend handles the failure, **Then** a detailed diagnostic entry (timestamp, operation, device identifier, failure reason, and diagnostic context) is written to the backend error log with all passwords and passphrases redacted.
3. **Given** normal, successful operations occur, **When** inspecting the backend log, **Then** no routine informational entries are written; only error events are persisted.
4. **Given** error logs accumulate over time, **When** the periodic cleanup threshold (age or storage size limit) is reached, **Then** the system automatically prunes or rotates old error logs so log storage never grows unbounded.

---

### User Story 7 - Advanced AirPort Express Options (Power User Controls) (Priority: P3)

A power user opts into a clearly separated "Advanced" section (hidden by default so standard views stay uncluttered and straightforward) to access capabilities omitted from modern Apple AirPort Utility: SNMP monitoring configuration, remote syslog and device log inspection, status LED behavior control, advanced wireless radio tuning (transmit power, multicast rate, interference robustness), Ethernet port speed/duplex and static routing, live AirPlay 2 endpoint diagnostics, and a guarded raw configuration inspector.

**Why this priority**: Adds high-value power-user capabilities without cluttering P1/P2 everyday workflows for AirPort Express AirPlay 2 management.

**Independent Test**: Can be fully tested by confirming advanced settings are hidden in standard views, opening the Advanced section, inspecting live read-only AirPlay 2 endpoint diagnostics and raw properties, and validating confirmation prompts and backup reminders when modifying an advanced setting such as SNMP, remote syslog, or status LED behavior.

**Acceptance Scenarios**:

1. **Given** a user opens standard Base Station, AirPlay, Wireless, Internet, or Network views, **When** they browse everyday controls, **Then** advanced power-user options remain hidden inside the clearly separated Advanced section so standard screens stay uncluttered and straightforward.
2. **Given** a power user opens the Advanced section and enables or modifies an advanced setting (such as SNMP monitoring, remote syslog, or status LED behavior), **When** they submit the change, **Then** the utility validates the input, explains the impact in plain language, and requires explicit user confirmation before writing to the device.
3. **Given** a power user opens live AirPlay 2 endpoint diagnostics or the raw configuration property inspector, **When** inspecting the device, **Then** all views default to read-only, and attempting any raw property modification displays an explicit confirmation prompt with a recommendation to export a configuration backup first.

---

### Edge Cases

- **Unreachable or offline device**: If a previously visible AirPort Express loses power or disconnects mid-session, the UI transitions its status cleanly to unavailable, prevents stale writes, and displays a friendly reconnection message while logging the underlying timeout.
- **Wrong password or credential lockout**: Entering an invalid base station password or Web UI password shows a clear, non-technical authentication error, never logs the entered password, and allows retry without crashing or corrupting state.
- **Self-lockout configuration change**: Attempting to disable Wi-Fi or change IP/Bridge settings in a way that could sever the current connection triggers a clear warning before applying changes.
- **HomeKit-managed AirPlay 2 state**: On an AirPort Express A1392 running AirPlay 2 firmware paired with Apple Home, AirPlay speaker settings may be locked or synchronized with HomeKit; the utility must detect and communicate this clearly rather than failing silently.
- **Unsupported legacy AirPort hardware**: If an older 802.11g/early base station that uses incompatible legacy management is discovered, the utility clearly informs the user that the model is unsupported rather than displaying garbled data.
- **Concurrent edits (Desktop + Web UI)**: If two sessions attempt to modify the same base station simultaneously, the utility detects stale state or rejects conflicting writes with a clear prompt to refresh before retrying.
- **Web UI exposed on a shared network**: Unauthenticated requests to any Web UI endpoint or action are denied; repeated failed Web UI sign-in attempts are rate-limited to protect against brute-force guessing.
- **Log storage limits**: If a network outage causes rapid repeated errors, automatic log rotation and periodic cleanup prevent disk exhaustion.

## Requirements *(mandatory)*

### Functional Requirements

#### Discovery, Topology & Read-Only Inspection
- **FR-001**: System MUST automatically discover AirPort base stations on the local network and display a live inventory and network topology overview (base station name, model, IP address, firmware version, connection path, and status indicator).
- **FR-002**: System MUST allow users to connect manually to any AirPort base station by entering its IP address (or hostname) and password ("Configure Other"), supporting devices on specific IPs or non-broadcast subnets.
- **FR-003**: System MUST display active device warnings, status light conditions, and connected wireless/guest client details (client name/identifier, IP address, MAC address, and connection metrics where reported by the device).
- **FR-004**: Opening, discovering, and inspecting a base station MUST be strictly read-only and MUST NOT modify any setting on the device until the user explicitly saves and confirms changes.

#### AirPlay & AirPlay 2 Configuration (Primary Focus)
- **FR-005**: System MUST read and update AirPort Express AirPlay settings, including Enable/Disable AirPlay, AirPlay Speaker Name, AirPlay Speaker Password (set, verify, clear), and Enable AirPlay over WAN.
- **FR-006**: System MUST detect when an AirPort Express is configured as a HomeKit / AirPlay 2 accessory and display clear guidance indicating when AirPlay access settings are managed by Apple Home.

#### Core AirPort Express & AirPort Utility Configuration
- **FR-007**: System MUST read and update **Base Station** settings: base station name, base station password, allow setup over WAN, time/NTP configuration, status LED/logging/SNMP preferences (where supported by the model), and diagnostics preferences.
- **FR-008**: System MUST read and update **Internet** settings: connection method (DHCP, Static, PPPoE), IPv4 address, subnet mask, router address, DNS servers, domain name, and IPv6 configuration options.
- **FR-009**: System MUST read and update **Wireless** settings: network mode (Create a wireless network, Extend a wireless network, Join a wireless network / Client Mode, and Off), SSID, wireless security mode and passphrase, guest network settings, and advanced wireless options (5 GHz name, country/region, channels, radio mode, hidden network).
- **FR-010**: System MUST read and update **Network** settings: router mode (DHCP and NAT, DHCP Only, Off / Bridge Mode), DHCP range, DHCP reservations, port mapping/forwarding rules, timed/MAC access control, and network options (lease time, NAT-PMP, IGMP snooping, default host).
- **FR-011**: System MUST support model-specific **Auxiliary Hardware** features for 1:1 AirPort Utility parity: USB printer sharing and WPS printer addition (where supported by AirPort Express and other models) and Disks/File Sharing configuration (on AirPort Extreme and Time Capsule models).

#### Maintenance, Safety & Recovery
- **FR-012**: System MUST support exporting and importing base station configurations (full or selective) in both Apple's `.baseconfig` format (for interoperability) and a dedicated native backup format that preserves Advanced Options and any settings unsupported by Apple's `.baseconfig`.
- **FR-013**: System MUST support optional per-device storage of base station and AirPlay passwords in the operating system's native secure credential store (opt-in per device, defaulting to session-only memory when not saved) and MUST require user verification before displaying saved passwords or equivalent network passwords.
- **FR-014**: System MUST support Base Station Restart, Restore Default Settings (factory reset), and Firmware Update/Rollback actions. Firmware Update/Rollback MUST support both user-supplied local firmware files and optional online lookup of Apple's official firmware catalog, MUST verify hardware model compatibility and file integrity before flashing, and MUST be isolated in a separate dedicated area with prominent bricking and safety warnings to prevent accidental use.
- **FR-015**: System MUST present a clear summary of pending changes and require explicit user confirmation before applying any configuration write, restart, factory reset, or firmware operation, and MUST warn the user when a change may disconnect the active management path.
- **FR-016**: System MUST provide optional background monitoring for base station problems (such as flashing amber status or offline state) with user-configurable monitoring preferences.

#### Multi-Platform Support & Password-Protected Web UI
- **FR-017**: System MUST deliver a shared cross-platform core and a native macOS desktop experience on Apple Silicon (following the modern macOS Liquid Glass visual design language) as the Phase 1 serviceable release.
- **FR-018**: System MUST extend the shared core in Phase 2 to support running on macOS, Linux, and Windows with an optional password-protected Web UI that enables authorized users to manage AirPort devices from any modern web browser across the local network.
- **FR-019**: The Web UI MUST require password authentication before exposing any device inventory, settings, or administrative actions, MUST default to encrypted local HTTPS (supporting an auto-generated or user-supplied certificate) with an explicit opt-in HTTP mode for reverse-proxy or localhost-only deployments, MUST enforce session expiration and sign-out, and MUST rate-limit repeated failed login attempts.

#### Advanced Options (Beyond Standard AirPort Utility)
- **FR-025**: System MUST isolate advanced and power-user settings inside a clearly labeled Advanced section so standard configuration screens remain uncluttered and straightforward for everyday users.
- **FR-026**: System MUST expose advanced AirPort Express capabilities not shown in modern Apple AirPort Utility where supported by device firmware, including SNMP monitoring configuration (enable/disable, community string, WAN access), remote syslog server and device log inspection, status LED behavior control, advanced wireless radio tuning (transmit power, multicast rate, interference robustness), Ethernet port speed/duplex settings, and static routes.
- **FR-027**: System MUST provide read-only AirPlay 2 endpoint diagnostics (showing advertised speaker name, reachability, and pairing/access state) and a guarded raw configuration property inspector that warns the user and encourages exporting a backup before any raw modification.

#### Presentation, Error Handling & Logging
- **FR-020**: Every user-facing interface (native macOS app, cross-platform UI, Web UI, navigation, configuration forms, labels, alerts, menus, and status indicators) MUST be straightforward, uncluttered, and easy to navigate—using clear visual hierarchy, plain-language labels, brief inline guidance for non-obvious networking options, a strictly professional tone, and zero emojis.
- **FR-021**: All frontend error messages MUST be concise, plain-language, and user-friendly, explaining the issue and next step without exposing raw stack traces, internal protocol error codes, or technical dumps.
- **FR-022**: The backend MUST log detailed diagnostic information strictly for error events (omitting routine informational/success logs) to support troubleshooting, and MUST redact all sensitive secrets (base station passwords, Wi-Fi passphrases, AirPlay passwords, Web UI passwords) before writing.
- **FR-023**: The backend MUST automatically clean up and rotate error logs on a periodic schedule and enforce a storage size cap so logs never consume excessive disk space.
- **FR-024**: All protocol behavior and UI assets MUST be clean-room authored with no bundled or redistributed proprietary Apple software or assets.

### Key Entities

- **AirPort Base Station**: Represents a discovered or manually addressed AirPort device (e.g., AirPort Express 2nd Gen A1392, AirPort Extreme, Time Capsule); attributes include display name, model identifier, IP address, MAC address, firmware version, health status, active warnings, and capability profile.
- **AirPlay Audio Configuration**: Represents the AirPlay / AirPlay 2 settings of an AirPort Express; attributes include enabled state, speaker name, password-protection status, AirPlay over WAN flag, and HomeKit-managed indicator.
- **Network & Wireless Configuration**: Represents the Base Station, Internet, Wireless, and Network settings of a base station, along with staged pending edits and validation warnings prior to user confirmation.
- **Configuration Profile Backup**: A portable, exportable snapshot of a base station's settings supporting both Apple's `.baseconfig` interoperability format and a dedicated native full-fidelity format (preserving Advanced Options and unsupported properties), importable in full or selectively.
- **Web UI Session**: Represents an authenticated user session for the network-accessible Web UI, including session validity, idle expiration, and failed-attempt throttling state.
- **Error Log Entry**: A structured, backend-only diagnostic record created exclusively on errors, containing timestamp, operation category, target device identifier (non-sensitive), failure summary, and technical details with all credentials redacted.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can discover an online AirPort Express (or connect directly by IP address) and view its full Base Station and AirPlay status within 10 seconds of launching the application.
- **SC-002**: Users can view, edit, confirm, and persist AirPlay configuration changes (enable/disable, speaker name, password) on an AirPort Express A1392 in under 60 seconds with 100% accuracy verified upon re-read.
- **SC-003**: 100% of configuration writes, restarts, firmware operations, and factory resets require explicit user confirmation and display a clear impact warning before modifying hardware state.
- **SC-004**: Users on macOS, Linux, and Windows can authenticate to the password-protected Web UI over the local network and inspect or configure an AirPort Express without needing Apple's AirPort Utility installed; 100% of unauthenticated requests to Web UI device endpoints are rejected.
- **SC-005**: 0 emojis appear across all user-facing screens, dialogs, menus, and notifications, and 100% of simulated error scenarios (wrong password, unreachable IP, timeout, invalid input) display plain-language, actionable frontend messages with no raw stack traces.
- **SC-006**: Backend log files contain only error events (0 routine info/success entries during normal operation), 0 plaintext passwords or passphrases, and remain strictly within configured retention and disk size bounds after periodic automated cleanup.
- **SC-007**: Feature coverage achieves 1:1 functional parity with Apple's AirPort Utility across Base Station, AirPlay, Internet, Wireless, Network, Maintenance, and model-appropriate Auxiliary Hardware (Printers/Disks) workflows.
- **SC-008**: At least 90% of users can locate an AirPort Express and complete primary AirPlay or basic network configuration tasks on their first attempt without external documentation, using straightforward, plain-language controls.

## Assumptions

- **Constitution Alignment for Multi-Platform Delivery**: Per the project constitution, macOS Apple Silicon receives a native Liquid Glass desktop application (Principles I and III). To fulfill cross-platform support (macOS, Linux, Windows) and network accessibility without violating the macOS native requirement, delivery is phased: Phase 1 builds the shared cross-platform core and native macOS Liquid Glass desktop app; Phase 2 adds the cross-platform, password-protected Web UI service runnable on macOS, Linux, and Windows.
- **Clean-Room Interoperability**: Existing open-source community projects (`jackhumphries/airport-utility` and `tdsojohn/airport-express-tools`) and non-destructive, read-only observation of the local `AirPort Utility.app` serve strictly as interoperability references; all application code and visual assets will be authored clean-room in compliance with Constitution Principles IV and V.
- **Target Hardware Scope**: Primary verification targets 802.11n/802.11ac AirPort base stations running 7.x firmware, with AirPort Express 2nd Generation (A1392) configured as an AirPlay 2 receiver as the P1 reference device (including direct IP access on local subnets such as `x.x.30.128`). Legacy pre-7.x 802.11g base stations are out of scope for v1 and will display a clear unsupported-model notice if discovered.
- **Web UI Network Exposure**: The password-protected Web UI is intended for trusted local-area network (LAN) administration by default and is disabled until explicitly enabled and configured with an access password by the user.
- **Default Error Log Retention**: Unless customized by the user, automatic periodic cleanup retains backend error logs for up to 14 days and caps total error log disk usage at 10 MB, rotating and pruning older entries automatically.
- **Legacy Apple Cloud Services**: Deprecated Apple cloud services previously present in AirPort Utility (such as Back to My Mac, which Apple discontinued in 2019) are omitted from active configuration unless needed purely for read-only display of legacy stored profiles.
- **User Manual Deliverable**: A comprehensive User Manual covering installation, AirPort Express AirPlay 2 setup, cross-platform Web UI usage, and advanced options will be authored once the application reaches a serviceable level.
