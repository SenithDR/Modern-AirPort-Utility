# Feature Specification: Cross-Platform Standalone Service and Docker Deployment

**Feature Branch**: `003-cross-platform-standalone-service`
**Created**: 2027-01-01
**Status**: Draft
**Input**: User description: "Standalone service. This should be cross compatible. Make compiled binaries to run 1. Natively on each operating system as a service with an interactive 1st run config helper (auto check port availability, if not allow the user to enter another one, web login password set, etc.) 2. Docker based installation option to those who prefer that approach."

## Clarifications

### Session 2027-01-01

- Q: When the standalone service starts in a non-interactive environment (such as Docker) without an existing configuration file or password environment variable, how should it initialize the Web UI login password? -> A: Start in a locked first-run setup mode that prompts the first browser visitor to create the Web UI password before any device management routes become accessible.
- Q: How should the headless standalone service handle AirPort base station passwords across restarts? -> A: Default to keeping base station passwords in memory only for active authenticated sessions (never persisted to disk), with a Web UI Settings toggle allowing the user to opt in to encrypted-at-rest persistence in the persistent data directory (or OS credential store) for automatic sign-in.
- Q: Should the standalone service allow an explicit opt-in plain HTTP mode for users running behind a TLS-terminating reverse proxy (such as Nginx, Traefik, or Caddy)? -> A: Default to HTTPS (automatic self-signed or custom certificate), with an explicit opt-in plain HTTP mode for reverse-proxy deployments.
- Q: How should precompiled standalone binaries and Docker images be published and distributed for releases? -> A: Publish native binaries (Linux, Windows, macOS) to GitHub Releases and multi-arch Docker images to GitHub Container Registry (ghcr.io), alongside repository Dockerfile and Compose configuration files.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Interactive First-Run Configuration Helper (Priority: P1)

An administrator downloads or installs the standalone Tarmac service on Linux, Windows, or macOS and runs the first-run setup helper from a terminal. The helper guides them through checking whether the default listening port (3232) is available, prompting for and re-verifying an alternative port if it is occupied, choosing network exposure (local network vs. localhost only), setting and confirming a Web UI login password with masked input, choosing HTTPS/TLS mode (automatic self-signed or custom certificate files), saving the configuration securely, and optionally installing and starting the background service.

**Why this priority**: Without a safe, guided first-run experience, users risk port conflicts, exposed unauthenticated interfaces, or manual configuration errors before the service can even start.

**Independent Test**: Run the setup helper in a clean environment with port 3232 both free and intentionally occupied, confirm it detects the conflict, accepts a valid replacement port, verifies it, stores a salted/hashed password without echoing it, writes a valid config file, and offers service installation.

**Acceptance Scenarios**:

1. **Given** a fresh installation with no existing configuration and port 3232 free, **When** the user runs the first-run setup helper, **Then** it automatically verifies port 3232 is available and offers it as the default selection.
2. **Given** port 3232 is already occupied by another process, **When** the user runs the first-run setup helper, **Then** it reports the conflict in plain language, prompts for a replacement port in the range 1024 to 65535, and re-verifies availability before accepting it.
3. **Given** the user reaches the Web UI password step, **When** they enter and confirm a password, **Then** input is masked, weak/empty passwords are rejected with clear guidance, and only a salted cryptographic hash is saved to disk.
4. **Given** the user completes the prompts, **When** configuration is saved, **Then** the helper displays the resulting Web UI URL, offers to install and start the OS background service, and writes the configuration file with restrictive owner-only permissions.
5. **Given** an existing configuration already exists, **When** the user re-runs the setup helper, **Then** it preserves existing known devices, backups, and diagnostics unless explicitly overwritten.

---

### User Story 2 - Native Compiled Standalone Service Across Operating Systems (Priority: P1)

A user on Linux, Windows, or macOS wants to run Tarmac as a dedicated, headless background service without needing a desktop GUI, package manager, or developer toolchain. They run a precompiled native binary that can be installed, started, stopped, checked for status, and uninstalled as a native OS background service with automatic startup on boot, serving the full-parity Liquid Glass Web UI and installable Progressive Web App (PWA).

**Why this priority**: Core goal of the feature is cross-platform availability beyond the macOS desktop app so AirPort Express and AirPlay 2 devices remain manageable on any home server or workstation.

**Independent Test**: On each supported OS target (Linux, Windows, macOS), install the compiled binary with no runtime dependencies, execute lifecycle commands (install, status, stop, start, uninstall), reboot or restart the service manager, and verify the HTTPS Web UI responds and manages an AirPort Express device.

**Acceptance Scenarios**:

1. **Given** a precompiled standalone binary for Linux, Windows, or macOS, **When** the user executes the service without installing any external runtime or compiler, **Then** it starts cleanly and serves the full-parity Web UI over HTTPS.
2. **Given** the user runs the native service install command, **When** installation completes, **Then** the service is registered with the host operating system to start automatically on boot and restart cleanly after unexpected termination.
3. **Given** the service is installed and running, **When** the user invokes status, stop, start, or uninstall commands, **Then** each action completes reliably and reports plain-language status without leaking secrets.
4. **Given** the user lacks elevated privileges to register a system-wide service, **When** they attempt installation, **Then** the tool either falls back to a user-level background service (where supported) or prints clear, actionable instructions for running with the required privileges.
5. **Given** the standalone service is running, **When** a user accesses it from a desktop or mobile browser, **Then** they receive the same Liquid Glass Web UI, topology map, and PWA install experience as the embedded desktop Web UI.

---

### User Story 3 - Docker-Based Installation and Container Operations (Priority: P2)

A home-lab or server user prefers managing services in containers. They deploy Tarmac using a published multi-architecture container image and a ready-to-use Compose configuration. All settings can be supplied via environment variables or a mounted configuration file, persistent state lives in a single mounted volume, health checks report service readiness, and shutdown signals stop the service cleanly.

**Why this priority**: Docker is a standard deployment model for self-hosted network utilities on NAS devices, home servers, and Linux hosts.

**Independent Test**: Launch the container with a fresh volume and environment variables, confirm it starts non-interactively without hanging on prompts, passes its health check, persists configuration across container recreation, responds to stop signals within seconds, and documents how to enable LAN discovery versus direct-IP connection.

**Acceptance Scenarios**:

1. **Given** a Docker host (amd64 or arm64), **When** the user starts the container using the provided Compose file or container run command, **Then** it pulls or builds the matching architecture image and starts serving the Web UI without requiring interactive terminal input.
2. **Given** configuration is supplied via environment variables or a mounted config file, **When** the container starts, **Then** it honors the configured port, bind mode, initial password, and TLS settings without prompting.
3. **Given** the user mounts a persistent data volume, **When** the container is upgraded, recreated, or restarted, **Then** configuration, saved credentials, generated certificates, known devices, and backups remain intact.
4. **Given** the container runs in standard bridge networking versus host networking, **When** the user reviews deployment guidance or discovers devices, **Then** the documentation clearly explains that host networking enables automatic local-network discovery while bridge networking requires direct IP entry via Configure Other.
5. **Given** the container orchestrator polls the health check endpoint or sends a stop signal, **When** the service is healthy or terminating, **Then** the health check reports readiness accurately and shutdown flushes pending writes cleanly before exiting.

---

### User Story 4 - Headless Parity, Secret Protection, and Operational Diagnostics (Priority: P2)

An operator running the standalone service in production wants full feature parity with the desktop application (AirPort Express inspection, AirPlay 2 settings, network/wireless/base station configuration, advanced settings, firmware catalog and local `.basebinary` upload verification/flashing, backup export, and network layout visualization), strong credential security, plain-language error messages in the UI, and bounded error-only logs in the backend.

**Why this priority**: A headless service is only a viable replacement if it can perform every task users rely on while remaining safe to leave running continuously on a home network.

**Independent Test**: Authenticate to the headless service Web UI, exercise inspection, staging, AirPlay 2 edits, advanced configuration, firmware verification, backup export, and topology view; verify credential files contain only hashes, UI errors contain no stack traces, and backend logs redact secrets and rotate cleanly.

**Acceptance Scenarios**:

1. **Given** a user signed in to the standalone Web UI, **When** they inspect or manage an AirPort Express (2nd Generation, A1392) device, **Then** all desktop features (Summary, AirPlay 2, Base Station, Internet, Wireless, Network, Advanced, Firmware, Layout, Backup Export, Restart, Restore Defaults) are available and functional.
2. **Given** the service stores Web UI authentication credentials, **When** the configuration directory is inspected on disk, **Then** no plaintext password is present anywhere in configuration files, logs, or process output.
3. **Given** a device connection failure, invalid certificate, port bind failure, or firmware verification error occurs, **When** it is displayed in the UI or CLI, **Then** the message is written in plain, professional language without emojis, raw stack traces, or internal error codes.
4. **Given** the service runs continuously over time, **When** errors occur, **Then** only errors are recorded to the backend log, sensitive fields are redacted, and logs automatically prune after 14 days or 10 MB total size.

---

### Edge Cases

- **Occupied port at first run or subsequent boot**: If the chosen port is occupied during first-run setup, prompt for another port and re-verify. If the port becomes occupied on a later service restart, log a clear error and exit with a non-zero status explaining which port is in use rather than silently binding to an unexpected port.
- **Non-interactive environment (no TTY)**: Running the service inside Docker, CI, or a headless script must never hang waiting for terminal input. If no config exists and no password environment variable is provided, the service starts in a locked browser setup mode that requires the first visitor to create and confirm the Web UI password before any device management route is accessible; once created, the setup endpoint is permanently locked.
- **Insufficient privileges for system-level service registration**: Offer a user-level service option where supported, or print clear instructions for running the install command with elevated privileges.
- **Container bridge networking vs. host networking**: Automatic local-network discovery (mDNS/Bonjour) does not cross default container bridge boundaries; host networking enables discovery while bridge networking remains functional via direct-IP connection.
- **Missing or invalid custom TLS certificate files at startup**: Validate certificate and private key readability and matching pairs before binding; refuse to start with a plain-language diagnostic identifying the invalid file or mismatch rather than serving unencrypted HTTP unexpectedly.
- **Re-running first-run setup on an existing installation**: Preserve existing known devices, backups, and diagnostics; prompt before replacing an existing password or TLS configuration.
- **Invalid or out-of-range port input**: Reject non-numeric values, privileged ports below 1024 (unless explicitly allowed), and values above 65535 with clear inline feedback and re-prompting.
- **Empty or mismatched password confirmation**: Reject empty passwords and confirmation mismatches without revealing entered characters.
- **Graceful handling of concurrent or repeated lifecycle commands**: Starting an already-running service or stopping an already-stopped service reports current state cleanly without corrupting state files or returning confusing errors.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The standalone service MUST be distributed as precompiled native binaries published to GitHub Releases for Linux, Windows, and macOS (covering both x86_64 and arm64 architectures where applicable) that run without requiring a GUI, compiler, or external language runtime.
- **FR-002**: The standalone service MUST provide an interactive first-run configuration helper that runs automatically when launched interactively without an existing configuration file, and can also be invoked explicitly at any time to reconfigure the service.
- **FR-003**: The first-run helper MUST automatically test whether the default port (3232) is available before accepting it, and if occupied MUST inform the user and prompt for an alternative port (1024 to 65535), re-verifying availability until a free port is confirmed.
- **FR-004**: The first-run helper MUST allow the user to choose whether the Web UI binds to all network interfaces for LAN access or is restricted to localhost only.
- **FR-005**: The first-run helper MUST collect and confirm a Web UI login password using masked terminal input, rejecting empty, short (fewer than 8 characters), or mismatched entries, and MUST store only a salted cryptographic hash of the password.
- **FR-006**: The first-run helper MUST allow the user to select TLS certificate mode: automatic self-signed certificate generation (default), user-supplied custom certificate and private key files (validated before saving), or an explicit opt-in plain HTTP mode (with a clear warning that it should only be used behind a TLS-terminating reverse proxy or on localhost).
- **FR-007**: Configuration files written by the helper MUST be saved to the platform-appropriate persistent configuration directory with restrictive owner-only file permissions.
- **FR-008**: Upon completing first-run configuration, the helper MUST display the configured Web UI access URL and offer to install and start the native background service.
- **FR-009**: The standalone binary MUST support explicit service lifecycle commands to install, start, stop, restart, inspect status, and uninstall the native background service on Linux, Windows, and macOS.
- **FR-010**: Installing the native background service MUST configure automatic startup on OS boot and clean restart behavior upon unexpected exit.
- **FR-011**: If elevated privileges are required and missing during service installation, the tool MUST either install as a user-level service (where supported) or provide clear, actionable instructions without leaving partial broken state.
- **FR-012**: In non-interactive environments (no TTY, such as containers or automated deployments), the service MUST NEVER block waiting for terminal prompts; it MUST load configuration from an existing config file or environment variables, and if no Web UI password is configured yet, it MUST start in a locked browser setup mode that requires the first visitor to create and confirm the Web UI password before any device management API or view becomes accessible.
- **FR-013**: A multi-architecture Docker container image (supporting linux/amd64 and linux/arm64) published to GitHub Container Registry (`ghcr.io`), along with a repository `Dockerfile` and documented Compose configuration, MUST be provided for container-based deployment.
- **FR-014**: The container deployment MUST support configuration via environment variables (port, bind scope, Web UI password, TLS mode/certificate paths, data directory) as well as a mounted configuration file.
- **FR-015**: The container deployment MUST store all mutable state (configuration, credentials hash, TLS certificates, backups, known devices, and error logs) under a single configurable persistent data directory suitable for volume mounting.
- **FR-016**: The standalone service MUST expose a lightweight unauthenticated health check endpoint that returns service readiness without leaking device details, credentials, or internal diagnostics.
- **FR-017**: The standalone service MUST handle OS termination signals gracefully by closing active listeners, finishing or cancelling in-flight requests cleanly, and flushing pending writes before exiting.
- **FR-018**: The standalone Web UI served by the native service and Docker container MUST maintain full feature parity with the desktop application, including inspection, AirPlay 2 settings, base station/internet/wireless/network/advanced configuration, strict firmware verification and flashing, backup export, network layout topology, restart, restore defaults, and responsive mobile/PWA support.
- **FR-019**: Re-running the first-run setup helper on an existing installation MUST preserve known devices, backups, and diagnostics by default unless the user explicitly chooses to reset them.
- **FR-020**: All user-facing CLI output, prompts, Web UI text, and error messages MUST be professional, straightforward, free of emojis, and written in plain language without exposing raw stack traces or secrets.
- **FR-021**: Backend logging MUST record errors only, automatically redact passwords, tokens, and personal/device identifiers, and enforce automatic retention pruning (maximum 14 days age and 10 MB total size).
- **FR-022**: Deployment documentation MUST clearly explain the difference between host networking (enables automatic local-network discovery) and bridge networking (uses direct-IP connection via Configure Other) for Docker deployments.
- **FR-023**: By default, the standalone service MUST keep AirPort base station passwords in memory only for active authenticated sessions and MUST NOT persist them to disk. A setting in the Web UI Settings view MUST allow the user to opt in to persisting base station passwords encrypted at rest (in the persistent data directory or OS credential store) for automatic sign-in across restarts, as well as disabling persistence and clearing stored device passwords.
- **FR-024**: Unlike the macOS desktop app (which hosts service preferences in a native Settings window), the standalone service Web UI MUST include a dedicated Settings menu and view allowing authenticated users to inspect and manage service settings (listening port, bind scope, TLS mode and certificate status, changing the Web UI login password, toggling/clearing encrypted device password persistence, and viewing service version/status).

### Key Entities

- **StandaloneServiceConfig**: Persistent service configuration containing listening port, network bind scope (LAN vs. localhost only), hashed Web UI login credential with salt, TLS mode (automatic self-signed (default), custom certificate/key paths, or explicit opt-in plain HTTP for reverse-proxy deployments), persistent data directory location, optional `persistDevicePasswords` preference (default `false`) with encrypted credential store reference, and optional log retention overrides.
- **ServiceInstallationState**: Represents the host OS background service registration state, including installation scope (system-wide vs. user-level), boot auto-start status, running state, active process status, and resolved service identifier.
- **ContainerDeploymentProfile**: Captures container-specific runtime configuration including environment variable mappings, persistent volume mount path, network mode (host vs. bridge), health check endpoint behavior, and exposed port configuration.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A user can go from downloading the standalone binary to having a configured, running HTTPS Web UI service in under 3 minutes using only the interactive first-run helper.
- **SC-002**: 100% of port conflict tests during first-run setup detect the occupied port, reject it, accept a valid replacement port, and bind successfully on the verified port.
- **SC-003**: Native standalone binaries start and pass a readiness check on Linux, Windows, and macOS with zero external runtime or compiler dependencies installed.
- **SC-004**: A Docker container started with a valid Compose file and persistent volume becomes healthy in under 15 seconds, preserves all configuration and backups across container recreation, and shuts down cleanly within 10 seconds of receiving a stop signal.
- **SC-005**: 100% of credential storage audits confirm zero plaintext passwords exist in configuration files, encrypted device credential stores, environment dumps, CLI output, or backend logs.
- **SC-006**: The headless service Web UI achieves 100% functional parity with the desktop application for all core AirPort Express and AirPlay 2 management workflows across desktop and mobile browsers.
- **SC-007**: Backend error logs never exceed 10 MB total disk usage or 14 days retention age during continuous operation.

## Assumptions

- Users deploying on Linux, Windows, or macOS have basic local network connectivity to their AirPort Express base stations (or can route to their IP address).
- Default Web UI port remains 3232 to stay consistent with the embedded Web UI in the macOS desktop application.
- TLS is enabled by default using an automatic self-signed certificate unless the user supplies custom certificate files; plain unencrypted HTTP is disabled by default and only available via explicit opt-in for TLS-terminating reverse-proxy deployments.
- Automatic local-network discovery (mDNS/Bonjour) works natively on LAN-connected hosts and in Docker host-network mode; environments using Docker bridge networking or routed subnets can still manage devices directly via IP address.
- Existing configuration export formats (`.baseconfig` and `.apxconfig`) and strict Apple `.basebinary` firmware verification rules are shared between the desktop app and the standalone service.
- Exact implementation mechanisms (language toolchain, OS-specific service manager integration, container base image, and CI release packaging) will be finalized during the technical planning phase.
