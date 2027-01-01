# Feature Specification: Visual Network Layout, Embedded Web UI, Custom TLS Certificates, and Background Mode

**Feature Branch**: `002-topology-webui-background`

**Created**: 2027-01-01

**Status**: Draft

**Input**: User description: "1. Add a network layout display similar to the official app (on-demand button). 2. macOS app can launch an embedded self-contained Web UI on port 3232 by default with port selection if occupied, configurable in GUI Settings. 3. Allow selecting custom TLS certificates in the UI. 4. Allow running as a background process with auto-start at login, choice to launch with window open or hidden, and toggle for showing a macOS menu bar icon while running in the background."

## Clarifications

### Session 2027-01-01

- Q: Which network interfaces should the embedded Web UI listen on by default when enabled? -> A: Option A - Listen on all local network interfaces (`0.0.0.0`) by default over HTTPS, with an optional Settings toggle to restrict access to this Mac only (`127.0.0.1`).
- Q: Which custom TLS certificate file formats should the Settings UI accept for the embedded Web UI? -> A: Option A - Support both separate PEM certificate (`.crt`/`.pem`) + private key (`.key`/`.pem`) files and PKCS#12 (`.p12`/`.pfx`) bundles with an optional import passphrase.
- Q: How should the on-demand Network Layout view open when you click its button? -> A: Option C - Open the Network Layout in a separate standalone window that can stay open alongside the main window.
- Q: How should the macOS Dock icon behave when Tarmac is running in the background with its main window closed or launched hidden? -> A: Option B - Always hide the Dock icon while running in the background; reopening Tarmac from Spotlight, Applications, or Finder must activate and show the already running instance rather than launching a second instance.
- Q: When are background execution and automatic launch at login available? -> A: Only when the embedded Web UI is enabled. Disabling the embedded Web UI disables background-mode controls, stops background persistence, hides the background menu bar icon, and unregisters launch at login automatically.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - On-Demand Visual Network Layout (Priority: P1)

A user wants to see a clear visual diagram of their AirPort network topology similar to the classic AirPort Utility map, without giving up the clean modern sidebar list view. They click a dedicated "Network Layout" button on demand to open the visual layout view. The diagram shows an Internet/upstream network node at the top, connected to each discovered AirPort base station with distinct visual links indicating wired Ethernet versus wireless connections, live status indicators (online, warning, offline), device names, model labels, and AirPlay speaker names. Selecting a device node highlights it and lets the user inspect a quick summary or jump straight to its configuration tabs.

**Why this priority**: Many users rely on the visual topology map to confirm at a glance how their AirPort base stations are connected (wired vs. wireless, online vs. warning) and to jump directly into configuring any unit.

**Independent Test**: Open the Network Layout view from its dedicated button with zero, one, or multiple discovered base stations. Verify the diagram accurately reflects connection medium, online/warning status, and AirPlay speaker names, and that clicking a device opens its summary/settings.

**Acceptance Scenarios**:

1. **Given** one or more AirPort base stations are discovered, **When** the user clicks the "Network Layout" button, **Then** a separate standalone Network Layout window opens (which can stay open alongside the main window) displaying the upstream/Internet node connected to each base station with status indicators, device name, model label, and AirPlay speaker name (when available).
2. **Given** a base station is connected over wired Ethernet versus wireless, **When** rendered in the Network Layout, **Then** the connecting line and label clearly distinguish wired Ethernet links from wireless links.
3. **Given** the user clicks a device node in the Network Layout, **When** the node is selected, **Then** the user can view a concise status summary and open that device's configuration view directly.
4. **Given** no base stations are currently discovered, **When** the user opens the Network Layout, **Then** the view shows the upstream/Internet node alongside a clear, helpful message and a quick action to refresh discovery or connect by IP address.

---

### User Story 2 - Self-Contained Embedded Web UI in macOS App Settings (Priority: P1)

A user wants to manage their AirPort Express devices from other devices on the local network (phones, tablets, Linux, or Windows PCs) without running any separate command-line tool or installing extra binaries. Inside the macOS app's Settings screen, they can enable the built-in Web UI, which is packaged directly inside the macOS application bundle as a single self-contained app. By default, it uses port `3232`. If port `3232` is already occupied by another service, the app notifies the user in plain language and lets them enter a different valid port. Users can set or update the Web UI password, start or stop the server, view live running status, and copy or open the local access URL.

**Why this priority**: Making the Web UI self-contained and manageable from the macOS Settings removes all terminal setup friction and fulfills the single-bundle desktop experience.

**Independent Test**: Open Settings, set a Web UI password, and start the embedded Web UI on port `3232`. Confirm the URL opens in a browser and requires the configured password. Occupy port `3232` with another process and confirm Tarmac reports the conflict clearly and runs cleanly on a user-selected alternate port (for example, `3233`).

**Acceptance Scenarios**:

1. **Given** the user opens Settings on macOS, **When** they view the Web UI section, **Then** they see controls to enable/disable the embedded Web UI, configure the listening port (defaulting to `3232`), set/change the Web UI password, view live running status, and copy or open the access URL.
2. **Given** port `3232` is free and a Web UI password is set, **When** the user starts the embedded Web UI, **Then** the server starts inside the same application without launching external helpers, listens on port `3232`, and serves the password-protected Web UI over HTTPS.
3. **Given** port `3232` is already in use by another process, **When** the user attempts to start the embedded Web UI on port `3232`, **Then** the app shows a clear, actionable conflict message without crashing and allows the user to choose another valid port (`1024-65535`).
4. **Given** no Web UI password has been configured yet, **When** the user tries to start the embedded Web UI, **Then** the app prevents starting an unprotected server and prompts the user to set a password first.
5. **Given** the Web UI is running, **When** the user clicks Stop or disables the Web UI, **Then** the server shuts down cleanly and stops accepting connections immediately.

---

### User Story 3 - Custom TLS Certificate Selection in UI (Priority: P2)

A user who runs a local certificate authority or wants browser-trusted HTTPS certificates for the embedded Web UI wants to choose their own certificate and private key files directly inside the Settings UI. By default, Tarmac continues to provide an automatic self-signed certificate so HTTPS works out of the box. When the user switches to a custom certificate, they can pick the certificate file and private key file using standard file pickers. Tarmac validates both files before activating them, shows the certificate's common name/subject and expiration date, reports clear errors if files are invalid, mismatched, or expired, and lets the user revert to the automatic certificate at any time.

**Why this priority**: Custom TLS certificates eliminate browser security warnings on managed home networks and improve trust while keeping zero-configuration defaults for everyday users.

**Independent Test**: Switch TLS mode to Custom in Settings, select a mismatched or corrupted file pair and verify rejection with a clear message. Select a valid matching certificate and key pair and verify metadata display, successful server startup, and ability to revert to the automatic self-signed certificate.

**Acceptance Scenarios**:

1. **Given** the user is in the Web UI Settings section, **When** they choose Custom TLS Certificate, **Then** they can pick a certificate file and a private key file via standard file selection dialogs.
2. **Given** the user selects a valid, non-expired, matching certificate and private key pair, **When** the app validates the pair, **Then** it displays the certificate subject/common name and expiration date and activates the custom certificate for the embedded Web UI.
3. **Given** the user selects a malformed file, an expired certificate, or a certificate that does not match the selected private key, **When** validation runs, **Then** the app rejects the pair with a plain-language explanation and keeps the previously working certificate active.
4. **Given** a custom certificate is active, **When** the user switches back to the automatic self-signed certificate, **Then** the app clears the custom selection and restores HTTPS using the automatic certificate.

---

### User Story 4 - Background Process, Auto-Start at Login, and Menu Bar Controls (Priority: P2)

A user who relies on Tarmac's embedded Web UI or ongoing AirPort status monitoring wants the app to stay running in the background even when its main window is closed, and to start automatically when their Mac boots and they log in. In Settings, they can control: (a) keeping Tarmac running in the background when the window closes, (b) launching automatically at login, (c) whether startup opens the main window or starts hidden in the background, and (d) whether to show a macOS menu bar icon while running in the background. When the menu bar icon is enabled, it provides quick status and actions (Open Tarmac, Web UI running status and URL copy/open, Start/Stop Web UI, Quit Tarmac). When the menu bar icon is hidden and the window is closed or launched hidden, reopening Tarmac from the Dock, Applications, or Spotlight brings the main window back immediately.

**Why this priority**: A self-contained Web UI is most useful when Tarmac can quietly run in the background across reboots without forcing a visible window or cluttered menu bar icon on users who prefer neither.

**Independent Test**: Enable background mode, auto-start at login, hidden launch, and menu bar icon toggle in Settings. Close the main window and verify the app stays alive with the Web UI still reachable. Toggle the menu bar icon off and on, verify its visibility updates immediately, and verify reopening the app restores the main window in both states.

**Acceptance Scenarios**:

1. **Given** background mode is enabled, **When** the user closes the main window, **Then** Tarmac remains running in the background, the embedded Web UI stays reachable, and background monitoring continues without quitting.
2. **Given** background mode is disabled, **When** the user closes the main window, **Then** Tarmac follows standard macOS window behavior and does not stay hidden unexpectedly when quit.
3. **Given** the user toggles "Start automatically at login" on or off, **When** the change is saved, **Then** the system login item registration reflects the setting immediately and reports a friendly message if system approval is required.
4. **Given** "Start automatically at login" is enabled, **When** the user chooses "Start hidden in background" versus "Open main window", **Then** subsequent automatic launches honor that visibility choice.
5. **Given** "Show menu bar icon when running in background" is enabled, **When** Tarmac is running in the background, **Then** a clean, emoji-free macOS menu bar icon appears offering Open Tarmac, Web UI status, Copy/Open Web UI URL, Start/Stop Web UI, and Quit actions.
6. **Given** "Show menu bar icon when running in background" is disabled and Tarmac is running hidden with no Dock icon, **When** the user launches or activates Tarmac from Spotlight, Applications, or Finder, **Then** the already running instance is brought forward and opens its main window immediately without launching a second instance or losing active background services.
7. **Given** the embedded Web UI is disabled, **When** the user views Background Mode settings, **Then** background execution, launch-at-login, startup visibility, and background menu bar icon controls are unavailable with a clear note explaining they require the embedded Web UI; if the user later disables the embedded Web UI while those options were enabled, Tarmac stops background persistence, hides the background menu bar icon, and unregisters launch at login automatically.

---

### Edge Cases

- What happens when port `3232` (or another user-entered port) is already bound by another application, or when the user enters a privileged port below `1024` or above `65535`? The app rejects invalid ports inline, explains port conflicts clearly without crashing, and prompts the user to select an available port.
- What happens when the user tries to start the embedded Web UI before setting an access password? The app blocks startup and directs the user to set a password in Settings first.
- What happens when a selected custom certificate file or private key file is unreadable, corrupted, password-protected/encrypted, expired, or mismatched? Validation fails gracefully with a plain-language message, leaves the previous valid TLS configuration intact, and records a redacted error entry in the diagnostic error log.
- What happens when a custom certificate file is moved or deleted after being configured? On the next start/reload, the app alerts the user clearly, avoids crashing, and allows picking a new file or reverting to the automatic certificate.
- What happens when the app is configured to launch hidden at login with the menu bar icon disabled? Activating the app via Spotlight, Finder, or the Dock always reopens the main window and never leaves the user locked out of Settings.
- What happens when the user enables the Network Layout with zero discovered devices or with devices reporting warnings/offline status? The upstream node remains visible with a clear empty-state message and refresh/direct-connect actions; devices with warnings display clear non-emoji status badges.
- What happens when the user changes the Web UI port or TLS certificate while the Web UI is currently running? The app restarts the embedded Web UI cleanly on the new port/certificate and updates the displayed access URL and status, or rolls back/reports a clear error if the new configuration fails to bind.
- What happens when the user disables the embedded Web UI while background mode and launch-at-login are enabled? Tarmac automatically turns off background mode, unregisters launch-at-login, hides the background menu bar icon, and returns to normal foreground app lifecycle.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The macOS application MUST provide an on-demand "Network Layout" button that opens a visual topology diagram in a separate standalone window that can stay open alongside the main window without replacing the default sidebar list view.
- **FR-002**: The Network Layout MUST display an upstream/Internet node connected to each discovered AirPort base station, distinguishing wired Ethernet links from wireless links with clear visual styling and labels.
- **FR-003**: Each base station node in the Network Layout MUST display the device name, model label, AirPlay speaker name (when available), and current status (online, warning, or offline) without using emojis.
- **FR-004**: Selecting a device node in the Network Layout MUST display concise connection details and provide a direct action to select and focus that device's configuration workspace in the main window.
- **FR-005**: The Network Layout MUST handle empty discovery states gracefully with refresh and direct IP connection actions.
- **FR-006**: The macOS application MUST embed the Web UI server and its web assets directly inside the single self-contained `.app` bundle, requiring no external binaries, sidecar executables, or command-line tools to launch.
- **FR-007**: The Settings screen MUST provide full controls for the embedded Web UI: enable/disable toggle, start/stop status indicator, listening port field, optional toggle to restrict access to this Mac only (`127.0.0.1`, defaulting to all local network interfaces `0.0.0.0` over HTTPS), password setup/change input, and actions to copy or open the local access URL.
- **FR-008**: The embedded Web UI MUST default to port `3232`.
- **FR-009**: If the configured port (including default `3232`) is already in use or invalid, the application MUST display a clear, actionable conflict message and allow the user to select an alternate port in the range `1024-65535`.
- **FR-010**: The embedded Web UI MUST require a configured access password stored securely in the system credential store before it can start accepting connections.
- **FR-011**: The embedded Web UI MUST serve traffic over HTTPS by default using an automatically generated local self-signed certificate when no custom certificate is selected.
- **FR-012**: The Web UI Settings section MUST allow users to choose between the automatic self-signed certificate and custom TLS certificates in either PEM pair format (`.crt`/`.pem` certificate + `.key`/`.pem` private key) or PKCS#12 bundle format (`.p12`/`.pfx` with an optional import passphrase), selected through standard file dialogs.
- **FR-013**: When a custom PEM pair or PKCS#12 bundle is selected, the application MUST validate that the file(s) are readable, well-formed, non-expired, and cryptographically matched before activating them.
- **FR-014**: After validating a custom certificate, the Settings UI MUST display its subject/common name and expiration date, and MUST allow reverting to the automatic self-signed certificate at any time.
- **FR-015**: If custom certificate validation fails or a previously selected file goes missing, the application MUST show a plain-language error, preserve the last working certificate state (or fall back safely before startup), and log only redacted error details.
- **FR-016**: When the embedded Web UI is enabled, the Settings screen MUST provide a "Keep running in background when window closes" option so the embedded Web UI and device monitoring continue operating after closing the main window.
- **FR-017**: When the embedded Web UI is enabled, the Settings screen MUST provide a "Start automatically at login" option that registers or unregisters the app as a system login item and clearly informs the user if system permission or approval is needed.
- **FR-018**: When the embedded Web UI is enabled and "Start automatically at login" is turned on, the Settings screen MUST allow users to choose whether automatic launch starts with the main window open or hidden in the background.
- **FR-019**: The Settings screen MUST provide a toggle to show or hide a macOS menu bar icon while the application is running in the background. While running in the background with no open windows, the Dock icon MUST always remain hidden (regardless of menu bar icon visibility) and reappear whenever a window is opened.
- **FR-020**: When enabled, the menu bar icon MUST display a professional, emoji-free menu offering quick actions to open the main window, inspect Web UI running status, copy or open the Web UI URL, start/stop the Web UI, and quit the application completely.
- **FR-021**: Tarmac MUST run as a single instance per user session. When the main window is hidden (at login or after closing) and the menu bar icon is disabled, reopening or activating Tarmac from Spotlight, Applications, or Finder MUST activate the already running instance and restore its main window while preserving any active Web UI session, rather than launching a duplicate instance.
- **FR-022**: All new UI views, menus, status labels, and error messages MUST remain emoji-free, professional, and plain-language, while backend logs record errors only with mandatory secret redaction (never logging Web UI passwords, base station passwords, or private key contents).
- **FR-023**: Background execution, launch-at-login, startup window visibility, and background menu bar icon controls MUST only be available when the embedded Web UI is enabled. When the embedded Web UI is disabled, the application MUST disable those controls with an explanatory note, stop any active background persistence, hide the background menu bar icon, and unregister automatic launch at login so the app never runs in the background without an active Web UI.

### Key Entities

- **NetworkTopologyNode**: Represents an element on the visual layout diagram (upstream Internet/router node or AirPort base station) with display name, model label, optional AirPlay speaker name, connection status, and warning summary.
- **NetworkTopologyLink**: Represents a connection between two topology nodes, including connection medium (wired Ethernet or wireless) and link health state.
- **EmbeddedWebUISettings**: Persisted configuration for the built-in Web UI, including enabled preference, listening port (default `3232`), auto-start with app preference, live running state, active access URL, and whether an access password is stored securely.
- **TLSCertificateProfile**: Configuration and validation state for HTTPS serving, supporting automatic self-signed mode and custom certificate/key mode with file references, subject/common name, expiration date, and validation status.
- **BackgroundRuntimeSettings**: Persisted preferences governing background execution when the window closes, automatic launch at login, startup window visibility (open vs. hidden), and menu bar icon visibility while running in the background.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can open the visual Network Layout from the main window in a single click and identify each base station's online status, AirPlay name, and wired/wireless link type in under 5 seconds.
- **SC-002**: Users can enable, password-protect, and launch the self-contained embedded Web UI on default port `3232` from Settings in under 30 seconds without opening a terminal or installing separate binaries.
- **SC-003**: When port `3232` is already occupied, 100% of startup attempts surface a clear conflict message and let users recover by switching to an available port without restarting the app.
- **SC-004**: 100% of invalid, expired, missing, or mismatched custom TLS certificate pairs are rejected with actionable plain-language feedback and never crash the app or expose private key contents in logs.
- **SC-005**: When background mode and auto-start at login are enabled, the app respects the chosen launch visibility (open vs. hidden) and menu bar icon preference across restarts, while keeping the embedded Web UI reachable after closing the main window.
- **SC-006**: When running hidden with the menu bar icon disabled, reopening the application restores the main window on the first attempt without interrupting active background services.
- **SC-007**: Zero emojis, zero private key/password leaks in logs, and zero external executable dependencies exist in the packaged macOS application.

## Assumptions

- The embedded Web UI binds to all local network interfaces (`0.0.0.0`) on HTTPS by default so phones, tablets, and computers on the same LAN can connect securely once they enter the configured Web UI password; users can opt into restricting access to this Mac only (`127.0.0.1`) in Settings.
- Custom TLS certificates accept both separate PEM-encoded certificate (`.crt`/`.pem`/`.cer`) + private key (`.key`/`.pem`) files and PKCS#12 (`.p12`/`.pfx`) bundles with an optional import passphrase; passphrase-protected PKCS#12 import passphrases are never written to logs.
- The macOS app's existing single-process Web UI capabilities (authentication, rate limiting, AirPort configuration API, and static frontend assets) are reused and bundled inside the `.app` rather than duplicating server logic.
- Reopening the app via Finder, Spotlight, or the Dock always surfaces the main window even if the app launched hidden in the background with the menu bar icon disabled.
- Login item registration is scoped to the current user session on macOS and handles standard OS approval flows gracefully.
