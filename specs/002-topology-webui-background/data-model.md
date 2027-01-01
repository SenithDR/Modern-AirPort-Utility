# Data Model: Visual Network Layout, Embedded Web UI, Custom TLS Certificates, and Background Mode

**Feature**: `002-topology-webui-background`  
**Date**: 2027-01-01

## 1. Network Topology View Models (Derived, In-Memory)

### `NetworkTopologyNode`
| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | `"internet"` for upstream node, or `AirPortBaseStation.id` |
| `kind` | `NodeKind` | `.internet`, `.baseStation` |
| `displayName` | `String` | `"Internet / Upstream Router"` or `station.name` |
| `modelLabel` | `String?` | `station.modelDisplayName` (nil for upstream node) |
| `airPlaySpeakerName` | `String?` | AirPlay speaker name when available |
| `ipAddress` | `String?` | Device IPv4/host address |
| `firmwareVersion` | `String?` | Installed firmware version |
| `status` | `TopologyHealthStatus` | `.online`, `.warning`, `.offline` |
| `warningCount` | `Int` | Count of active `SafetyWarning` or health issues |
| `connectionMedium` | `TopologyLinkMedium` | `.upstream`, `.wiredEthernet`, `.wireless` |

### `NetworkTopologyLink`
| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | `"\(sourceID)->\(targetID)"` |
| `sourceID` | `String` | Parent node ID (currently `"internet"`) |
| `targetID` | `String` | Child `AirPortBaseStation.id` |
| `medium` | `TopologyLinkMedium` | `.wiredEthernet` (solid line) or `.wireless` (dashed line) |
| `status` | `TopologyHealthStatus` | `.online`, `.warning`, `.offline` |

**Derivation rule**: Built deterministically from `[AirPortBaseStation]`. Any `AirPortBaseStation` with `connectionPath == .ethernet` maps to `.wiredEthernet`; `.wifiClient` or `.wifiExtend` maps to `.wireless`. `.unknown` defaults to `.wiredEthernet` with label `"Connected"`.

---

## 2. Embedded Web UI Settings (Persisted in `UserDefaults`, password in Keychain)

### `EmbeddedWebUISettings`
| Field | Type | Default | Storage | Validation Rules |
|-------|------|---------|---------|------------------|
| `isEnabled` | `Bool` | `false` | `UserDefaults` | Enabling requires a stored Web UI password before server starts |
| `port` | `UInt16` | `3232` | `UserDefaults` | Must be in `1024...65535`; rejects occupied ports with clear error |
| `localhostOnly` | `Bool` | `false` | `UserDefaults` | `false` binds `0.0.0.0`; `true` binds `127.0.0.1` |
| `hasPassword` | `Bool` | `false` | Derived | True when Keychain item exists for `com.tarmac.utility.webui` |
| `serverState` | `EmbeddedWebServerState` | `.stopped` | Runtime | `.stopped`, `.starting`, `.running(url: String)`, `.failed(message: String)` |

**State transitions**:
- `.stopped` -> `.starting` (when `isEnabled == true`, password exists, port valid, TLS profile valid)
- `.starting` -> `.running(url)` (listener bound and ready)
- `.starting` -> `.failed(message)` (`EADDRINUSE`, invalid cert, missing password)
- `.running` -> `.starting` -> `.running` (when port, `localhostOnly`, or TLS certificate changes)
- `.running` -> `.stopped` (user clicks Stop, disables Web UI, or quits app)

---

## 3. TLS Certificate Profile (Persisted metadata in `UserDefaults`, identity in Keychain)

### `TLSCertificateMode`
- `.automaticSelfSigned` (default)
- `.customPEM`
- `.customPKCS12`

### `TLSCertificateProfile`
| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `mode` | `TLSCertificateMode` | `.automaticSelfSigned` | Active TLS source |
| `certificatePath` | `String?` | `nil` | PEM cert file path (`.crt`, `.pem`, `.cer`) |
| `privateKeyPath` | `String?` | `nil` | PEM private key file path (`.key`, `.pem`) |
| `pkcs12Path` | `String?` | `nil` | PKCS#12 bundle path (`.p12`, `.pfx`) |
| `subjectSummary` | `String?` | `nil` | Certificate CN / subject extracted on validation |
| `expiresAt` | `Date?` | `nil` | `NotAfter` validity date extracted on validation |
| `validationState` | `TLSCertificateValidationState` | `.valid` | `.valid`, `.invalid(reason: String)`, `.missing(reason: String)` |

**Validation rules**:
- File(s) must exist and be readable.
- PEM cert and key must parse as valid X.509 certificate and private key, and their public keys must match.
- PKCS#12 bundle must import cleanly with the provided optional passphrase (passphrase is never persisted or logged in plaintext).
- Certificate `expiresAt` must be in the future.
- Failed validation preserves the previously active valid profile and emits a redacted error entry to `FileErrorLogStore`.
- Reverting to `.automaticSelfSigned` clears custom file paths and restores the automatically generated self-signed identity.

---

## 4. Background Runtime Settings (Persisted in `UserDefaults`, strictly gated on `webUIEnabled`)

### `StartupWindowVisibility`
- `.openWindow` (default)
- `.hiddenInBackground`

### `BackgroundRuntimeSettings`
| Field | Type | Default | Validation / Gating Rule |
|-------|------|---------|--------------------------|
| `keepRunningInBackground` | `Bool` | `false` | Active only when `EmbeddedWebUISettings.isEnabled == true` |
| `launchAtLogin` | `Bool` | `false` | Active only when `EmbeddedWebUISettings.isEnabled == true`; synced with `SMAppService.mainApp` |
| `startupVisibility` | `StartupWindowVisibility` | `.openWindow` | Active only when `isEnabled && launchAtLogin` |
| `showMenuBarIconInBackground` | `Bool` | `true` | Active only when `isEnabled && keepRunningInBackground` |
| `loginItemStatusMessage` | `String?` | `nil` | Runtime status (e.g., `"Approval required in System Settings > Login Items."`) |

**Gating invariant (`FR-023`)**:
Whenever `EmbeddedWebUISettings.isEnabled` transitions from `true` to `false`:
1. `keepRunningInBackground` is forced inactive (UI disabled, `applicationShouldTerminateAfterLastWindowClosed` returns `true`).
2. `launchAtLogin` is unregistered via `SMAppService.mainApp.unregister()` and set to `false`.
3. Menu bar `NSStatusItem` is removed immediately.
4. `NSApp.setActivationPolicy(.regular)` is ensured if any window is visible.
