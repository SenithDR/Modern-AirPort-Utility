# Data Model: Cross-Platform Standalone Service and Docker Deployment

**Feature**: `003-cross-platform-standalone-service` | **Date**: 2027-01-01

## 1. StandaloneServiceConfig (`<data-dir>/config.json`)

Persistent service configuration saved with owner-only permissions (`0600` on POSIX, restrictive ACL on Windows).

| Field | Type | Default | Validation / Constraints |
|-------|------|---------|--------------------------|
| `schemaVersion` | `int` | `1` | Must equal `1` |
| `port` | `uint16` | `3232` | Range `1024..65535` (verified free during setup) |
| `bindAddress` | `string` | `"0.0.0.0"` | `"0.0.0.0"` (LAN access) or `"127.0.0.1"` (localhost only) |
| `tlsMode` | `string` | `"self-signed"` | One of `"self-signed"`, `"custom"`, `"http"` |
| `tlsCertPath` | `string` | `""` | Required when `tlsMode == "custom"`; readable PEM |
| `tlsKeyPath` | `string` | `""` | Required when `tlsMode == "custom"`; matching PEM private key |
| `webPasswordHash` | `string` | `""` | Hex-encoded `scrypt` derived key; empty triggers locked setup mode |
| `webPasswordSalt` | `string` | `""` | Hex-encoded 32-byte random salt |
| `persistDevicePasswords` | `bool` | `false` | Opt-in toggle (`FR-023`); default keeps passwords in memory only |
| `dataDir` | `string` | platform default | Absolute path to persistent data directory |
| `logMaxAgeDays` | `int` | `14` | Positive integer; capped at 14 days default |
| `logMaxTotalBytes` | `int64` | `10485760` | 10 MB default cap |
| `updatedAt` | `string` | RFC3339 UTC | Timestamp of last config update |

**State Transitions**:
- `Uninitialized` (`webPasswordHash == ""`) -> `Configured` (via CLI `setup`, `TARMAC_WEB_PASSWORD` env var, or `POST /api/setup` in locked browser setup mode).
- `Configured` -> `Configured` (via `setup` reconfigure, `reset-password`, or Web UI Settings update). Reconfiguration preserves `known-devices.json`, `backups/`, and `logs/` unless explicitly reset (`FR-019`).

## 2. DevicePasswordVault (`<data-dir>/vault.enc`, `<data-dir>/vault.key`)

Created only when `persistDevicePasswords` is enabled in Web UI Settings (`FR-023`). Removed immediately when persistence is disabled or cleared.

| Field (decrypted JSON payload) | Type | Description |
|--------------------------------|------|-------------|
| `schemaVersion` | `int` | Fixed `1` |
| `entries` | `map[string]VaultEntry` | Keyed by normalized device ID or IP |
| `entries[id].password` | `string` | Encrypted at rest via AES-256-GCM; never serialized to API responses or logs |
| `entries[id].updatedAt` | `string` | RFC3339 UTC timestamp |

**Envelope (`vault.enc`)**: 12-byte random GCM nonce + ciphertext + 16-byte authentication tag. Encryption key is 32 random bytes stored in `<data-dir>/vault.key` (`0600`).

## 3. ServiceInstallationState

Runtime representation returned by `tarmac-service service status`.

| Field | Type | Description |
|-------|------|-------------|
| `installed` | `bool` | Whether a native OS service definition exists |
| `scope` | `string` | `"system"`, `"user"`, or `"none"` |
| `serviceName` | `string` | OS service identifier (`tarmac-service` / `com.tarmac.service`) |
| `running` | `bool` | Current active state from OS service manager |
| `autoStart` | `bool` | Whether boot/login auto-start is enabled |
| `unitPath` | `string` | Unit/plist/SCM path (empty if not installed) |
| `message` | `string` | Plain-language status summary |

## 4. ContainerDeploymentProfile

Logical mapping of environment variables to `StandaloneServiceConfig` for container deployments.

| Environment Variable | Maps To | Default |
|----------------------|---------|---------|
| `TARMAC_DATA_DIR` | `dataDir` | `/data` |
| `TARMAC_PORT` | `port` | `3232` |
| `TARMAC_BIND` | `bindAddress` | `0.0.0.0` |
| `TARMAC_WEB_PASSWORD` | `webPasswordHash` + `webPasswordSalt` | empty (locked setup mode) |
| `TARMAC_TLS_MODE` | `tlsMode` | `self-signed` |
| `TARMAC_TLS_CERT` | `tlsCertPath` | empty |
| `TARMAC_TLS_KEY` | `tlsKeyPath` | empty |

## 5. ErrorLogRecord (`<data-dir>/logs/errors.jsonl`)

Append-only newline-delimited JSON containing errors only (`FR-021`).

| Field | Type | Description |
|-------|------|-------------|
| `timestamp` | `string` | RFC3339 UTC |
| `component` | `string` | Subsystem (`acp`, `web`, `tls`, `firmware`, `service`, `setup`) |
| `code` | `string` | Stable internal category code |
| `message` | `string` | Redacted error summary (passwords, tokens, and personal identifiers removed) |

**Retention Policy**: On startup and periodically during runtime, drop records older than `14` days and truncate oldest records if total file size exceeds `10 MB` (`SC-007`).
