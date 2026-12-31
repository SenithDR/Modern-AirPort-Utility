# Data Model: AirPort Express & AirPort Utility Replacement

**Feature**: `001-airport-express-utility` | **Date**: 2027-01-01 | **Branch**: `main`

All entities below reside in `Sources/AirPortCore/Models/` and are shared between the Phase 1 native macOS Liquid Glass app (`AirPortExpressApp`) and the Phase 2 cross-platform password-protected HTTPS Web UI (`AirPortWebServer`).

## 1. Core Device & Topology Entities

### `AirPortBaseStation`
Represents a discovered or manually addressed AirPort device.

| Field | Type | Validation / Notes |
|-------|------|--------------------|
| `id` | `String` | Stable identifier derived from MAC address (or host:port fallback before auth) |
| `name` | `String` | 1–63 characters, UTF-8; display name (e.g., `Living Room Base Station`) |
| `modelIdentifier` | `String` | e.g., `AirPort10,115` |
| `modelDisplayName` | `String` | e.g., `AirPort Express (2nd Generation, A1392)` |
| `ipAddress` | `String` | Valid IPv4 or IPv6 address |
| `hostname` | `String?` | Optional `.local.` mDNS hostname |
| `macAddress` | `String?` | Normalized `XX:XX:XX:XX:XX:XX` |
| `firmwareVersion` | `String` | e.g., `7.8.1` |
| `connectionPath` | `ConnectionPath` | `.ethernet`, `.wifiClient`, `.wifiExtend`, `.unknown` |
| `healthStatus` | `HealthStatus` | `.healthy`, `.warning`, `.offline`, `.unsupported` |
| `warnings` | `[DeviceWarning]` | Active device warnings in plain language |
| `capabilities` | `DeviceCapabilityProfile` | Flags governing visible tabs/controls |
| `isHomeKitManaged` | `Bool` | True when paired/locked as a HomeKit AirPlay 2 accessory |
| `lastSeenAt` | `Date` | Timestamp of last discovery or successful poll |

### `DeviceCapabilityProfile`
- `supportsAirPlay: Bool` (true for AirPort Express models)
- `supportsAirPlay2: Bool` (true for A1392 on 7.8+)
- `supportsUSBPrinter: Bool`
- `supportsWPS: Bool`
- `supportsDisksAndFileSharing: Bool` (Extreme / Time Capsule only)
- `supportsDualBandWiFi: Bool`
- `supportsSNMP: Bool`
- `supportsRemoteSyslog: Bool`
- `isSupportedFirmwareFamily: Bool` (false for pre-7.x legacy 802.11g units)

### `DeviceWarning`
- `code: String`
- `severity: WarningSeverity` (`.info`, `.caution`, `.critical`)
- `title: String` (plain-language, emoji-free)
- `explanation: String` (user-friendly next step)

### `ConnectedClient`
- `id: String` (MAC address)
- `name: String?`
- `ipAddress: String?`
- `macAddress: String`
- `interfaceType: String` (e.g., `2.4 GHz`, `5 GHz`, `Ethernet`, `Guest`)
- `signalStrengthRSSI: Int?`
- `dataRateMbps: Int?`

## 2. AirPlay & AirPlay 2 Entities (Primary Focus)

### `AirPlayConfiguration`
| Field | Type | Validation / Notes |
|-------|------|--------------------|
| `isEnabled` | `Bool` | Enable or disable AirPlay audio streaming |
| `speakerName` | `String` | 1–63 characters, non-empty when enabled |
| `hasPassword` | `Bool` | True if an AirPlay speaker password is currently set |
| `newPassword` | `SecretValue?` | Transient write-only field; never logged or serialized into plain JSON |
| `clearPassword` | `Bool` | Explicit flag to remove an existing AirPlay password |
| `allowOverWAN` | `Bool` | AirPlay over WAN toggle |
| `isHomeKitManaged` | `Bool` | Read-only indicator; when true, UI displays Apple Home management notice |

### `AirPlayEndpointDiagnostics` (Read-Only)
- `advertisedSpeakerName: String?`
- `serviceReachable: Bool`
- `protocolVersion: String?` (e.g., `1.1`)
- `sourceVersion: String?` (e.g., `366.0`)
- `firmwareBuild: String?` (e.g., `p20.78100.3`)
- `raopIdentifier: String?`
- `accessControlSummary: String` (plain-language pairing/password state)
- `lastCheckedAt: Date`

## 3. Core Configuration Entities

### `BaseStationConfiguration`
- `name: String` (1–63 chars)
- `hasBaseStationPassword: Bool`
- `newPassword: SecretValue?` (write-only)
- `allowSetupOverWAN: Bool`
- `timeZoneIdentifier: String?`
- `ntpServer: String?`
- `saveDiagnosticsAndUsage: Bool`
- `rememberPasswordInOSStore: Bool` (opt-in per device; defaults to false)

### `InternetConfiguration`
- `connectionMethod: InternetConnectionMethod` (`.dhcp`, `.staticIP`, `.pppoe`)
- `ipv4Address: String?` (validated IPv4 when `.staticIP`)
- `subnetMask: String?`
- `routerAddress: String?`
- `dnsServers: [String]` (validated IPv4/IPv6 addresses)
- `domainName: String?`
- `pppoeAccountName: String?`
- `pppoePassword: SecretValue?` (write-only)
- `ipv6Mode: IPv6Mode` (`.automatically`, `.manually`, `.linkLocalOnly`)

### `WirelessConfiguration`
- `networkMode: WirelessNetworkMode` (`.create`, `.extend`, `.joinClient`, `.off`)
- `ssid: String?` (required when mode != `.off`)
- `securityMode: WirelessSecurityMode` (`.none`, `.wpa2Personal`, `.wpaWpa2Personal`, `.wpa2Enterprise`)
- `passphrase: SecretValue?` (write-only; 8–63 chars for WPA2 Personal)
- `separate5GHzNetworkName: String?`
- `guestNetworkEnabled: Bool`
- `guestNetworkSSID: String?`
- `guestNetworkSecurity: WirelessSecurityMode?`
- `countryCode: String?`
- `channel24GHz: Int?` (`nil` = automatic)
- `channel5GHz: Int?` (`nil` = automatic)
- `radioMode: String?`
- `hiddenNetwork: Bool`

### `NetworkConfiguration`
- `routerMode: RouterMode` (`.dhcpAndNAT`, `.dhcpOnly`, `.bridgeMode`)
- `dhcpRangeStart: String?`
- `dhcpRangeEnd: String?`
- `dhcpLeaseMinutes: Int?`
- `dhcpReservations: [DHCPReservation]` (`description`, `macAddress`, `ipv4Address`)
- `portMappings: [PortMappingRule]` (`description`, `publicUDP`, `publicTCP`, `privateIP`, `privateUDP`, `privateTCP`)
- `accessControlEntries: [AccessControlEntry]` (`macAddress`, `description`, `schedule`)
- `natPMPEnabled: Bool`
- `igmpSnoopingEnabled: Bool`
- `defaultHostIP: String?`

### `AuxiliaryHardwareConfiguration`
- `printerSharingEnabled: Bool?` (AirPort Express / Extreme / Time Capsule)
- `printerName: String?`
- `wpsEnabled: Bool?`
- `diskSharingEnabled: Bool?` (Extreme / Time Capsule only)
- `diskShareSecureMode: String?`

## 4. Advanced Options Entities (Hidden by Default)

### `AdvancedConfiguration`
- `snmp: SNMPConfiguration` (`isEnabled`, `communityString: SecretValue?`, `allowOverWAN`)
- `remoteSyslog: RemoteSyslogConfiguration` (`isEnabled`, `serverHost`, `port`, `minimumLevel`)
- `statusLEDMode: StatusLEDMode` (`.normal`, `.activityFlash`, `.off` where firmware supports)
- `radioTuning: WirelessRadioTuning` (`transmitPowerPercent: Int` [10–100], `multicastRateMbps: Int?`, `interferenceRobustness: Bool?`)
- `ethernetPort: EthernetPortSettings` (`speedDuplex: String`)
- `staticRoutes: [StaticRoute]` (`destinationCIDR`, `gateway`, `interfaceName`)
- `rawProperties: [RawPropertyEntry]` (4-character ACP key, display type, redacted/plain value, `isSensitive`, `isReadOnly`)

## 5. Safety, Backup & Firmware Entities

### `PendingChangeSet`
- `deviceId: String`
- `baseSnapshotVersion: String` (used for concurrent-edit conflict detection)
- `diffs: [ConfigurationDiffItem]` (`section`, `fieldLabel`, `oldDisplayValue`, `newDisplayValue`, `isSensitive`)
- `warnings: [SafetyWarning]` (includes self-lockout warnings such as disabling Wi-Fi while connected wirelessly or switching away from active Bridge/IP path)
- `confirmationToken: String` (single-use, short-lived token minted by `SafetyGuard`)
- `expiresAt: Date`

### `ConfigurationBackup`
- `format: BackupFormat` (`.baseconfig`, `.apxconfig`)
- `schemaVersion: String`
- `exportedAt: Date`
- `sourceModelIdentifier: String`
- `sourceFirmwareVersion: String`
- `includesAdvancedOptions: Bool` (true for `.apxconfig`; false for `.baseconfig`)
- `sections: Set<BackupSection>` (enables full or selective import)
- `payload: Data`

### `FirmwarePackage` & `FirmwareVerificationResult`
- `source: FirmwareSource` (`.localFile(URL)`, `.appleCatalog(version: String)`)
- `targetModelIdentifier: String`
- `version: String`
- `sha256Digest: String`
- `sizeBytes: Int64`
- `isModelCompatible: Bool`
- `isIntegrityVerified: Bool`
- `verificationSummary: String` (plain-language)

## 6. Web UI Security & Backend Error Logging Entities

### `WebSession` & `RateLimitState`
- `sessionId: String` (cryptographically random token; stored in `HttpOnly; SameSite=Strict; Secure` cookie)
- `createdAt: Date`
- `lastActivityAt: Date`
- `expiresAt: Date`
- `RateLimitState`: `clientIP: String`, `failedAttempts: Int`, `windowStart: Date`, `lockedUntil: Date?`

### `ErrorLogEntry` & `LogRetentionPolicy`
- **Strictly error-only**: No info, debug, or success entries are ever persisted.
- `timestamp: Date` (ISO 8601 UTC)
- `operation: String` (e.g., `acp.connect`, `config.apply`, `backup.import`, `firmware.verify`)
- `deviceIdentifier: String?` (non-sensitive ID/model only)
- `errorCode: String`
- `userSummary: String` (mirrors frontend friendly message)
- `diagnosticDetail: String` (passed through mandatory secret-redaction filter before write)
- `LogRetentionPolicy`: `maxAgeDays: Int = 14`, `maxTotalBytes: Int64 = 10_485_760` (10 MB)

## 7. Device Lifecycle & Configuration Write State Machine

```text
Discovered
   │
   ▼  (user selects device or uses Configure Other + password)
Authenticating ──(error)──► Error (friendly UI message + redacted backend error log)
   │
   ▼  (authenticated read-only fetch)
ConnectedReadOnly
   │
   ▼  (user modifies form fields locally)
EditingStaged
   │
   ▼  (user requests Review Changes)
AwaitingConfirmation  (diff preview + self-lockout warnings + confirmationToken)
   │           │
   │ (cancel)  ▼ (user explicitly confirms)
   │        Applying ──(conflict / write error)──► Error
   │           │
   ▼           ▼
ConnectedReadOnly ◄── Verified ◄── Reconnecting (if network/Wi-Fi/restart triggered)
```
