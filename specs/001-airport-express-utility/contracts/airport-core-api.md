# Contract: `AirPortCore` Shared Swift API

**Feature**: `001-airport-express-utility` | **Date**: 2027-01-01

All UI layers (`AirPortExpressApp` on macOS in Phase 1 and `AirPortWebServer` on macOS/Linux/Windows in Phase 2) communicate exclusively through these `AirPortCore` protocols.

## 1. Discovery & Connection

```swift
public protocol DiscoveryService: Sendable {
    /// Streams live inventory updates for _airport._tcp, _airplay._tcp, and _raop._tcp.
    func discoverBaseStations() -> AsyncStream<[AirPortBaseStation]>

    /// Resolves a specific IP address or hostname ("Configure Other").
    func resolveDirect(host: String, port: UInt16) async throws -> AirPortBaseStation

    /// Performs read-only AirPlay 2 endpoint diagnostics for a device.
    func inspectAirPlayDiagnostics(for station: AirPortBaseStation) async throws -> AirPlayEndpointDiagnostics
}
```

## 2. Clean-Room ACP Protocol Client

```swift
public protocol ACPClient: Sendable {
    /// Authenticates and opens a read-only session to a base station.
    func connect(to station: AirPortBaseStation, password: SecretValue) async throws -> ACPSession

    /// Reads the complete device configuration snapshot without mutating state.
    func readSnapshot(session: ACPSession) async throws -> DeviceConfigurationSnapshot

    /// Reads raw 4-character ACP properties for the guarded Advanced inspector.
    func readRawProperties(session: ACPSession) async throws -> [RawPropertyEntry]

    /// Applies a validated, user-confirmed change set.
    func applyChanges(session: ACPSession, changeSet: PendingChangeSet, confirmationToken: String) async throws

    /// Restarts the base station (requires valid confirmation token).
    func restart(session: ACPSession, confirmationToken: String) async throws

    /// Restores factory defaults (requires valid confirmation token).
    func restoreDefaults(session: ACPSession, confirmationToken: String) async throws
}
```

## 3. Safety Guard (Mandatory Confirmation & Conflict Protection)

```swift
public protocol SafetyGuard: Sendable {
    /// Computes field-level diffs, detects self-lockout risks, and mints a single-use confirmation token.
    func previewChanges(
        current: DeviceConfigurationSnapshot,
        proposed: DeviceConfigurationSnapshot
    ) -> PendingChangeSet

    /// Validates a confirmation token for apply, restart, reset, raw edit, or firmware flash.
    func validateAndConsume(token: String, forDevice deviceId: String, action: SafetyAction) throws
}
```

## 4. Dual-Format Backups

```swift
public protocol BackupService: Sendable {
    /// Exports a base station snapshot to .baseconfig (interoperability) or .apxconfig (full-fidelity).
    func exportBackup(
        snapshot: DeviceConfigurationSnapshot,
        format: BackupFormat,
        sections: Set<BackupSection>
    ) throws -> ConfigurationBackup

    /// Parses and validates an imported backup file for full or selective restore.
    func importBackup(
        data: Data,
        format: BackupFormat,
        selectedSections: Set<BackupSection>?
    ) throws -> DeviceConfigurationSnapshot
}
```

## 5. Isolated Firmware Service

```swift
public protocol FirmwareService: Sendable {
    /// Optional online lookup of Apple's official firmware catalog.
    func fetchCatalog(for modelIdentifier: String) async throws -> [FirmwarePackage]

    /// Verifies model compatibility and cryptographic integrity before flashing.
    func verify(package: FirmwarePackage, for station: AirPortBaseStation) async throws -> FirmwareVerificationResult

    /// Flashes a verified firmware package (requires valid isolated confirmation token).
    func flash(
        session: ACPSession,
        package: FirmwarePackage,
        verification: FirmwareVerificationResult,
        confirmationToken: String,
        progress: @Sendable (Double) -> Void
    ) async throws
}
```

## 6. Credential Store

```swift
public protocol CredentialStore: Sendable {
    func save(password: SecretValue, forDevice deviceId: String, kind: CredentialKind) throws
    func load(forDevice deviceId: String, kind: CredentialKind) throws -> SecretValue?
    func delete(forDevice deviceId: String, kind: CredentialKind) throws
}
```

- Implementations: `KeychainCredentialStore` (macOS), `InMemoryCredentialStore` (session-only default), and Phase 2 Linux/Windows OS secret store adapters.

## 7. Error Handling & Error-Only Backend Logging Contract

```swift
public struct UserFacingError: Error, Sendable {
    /// Machine-readable category (never shown verbatim to end users).
    public let code: String
    /// Concise, plain-language, emoji-free summary for UI display.
    public let userTitle: String
    public let userMessage: String
    /// Actionable guidance for what the user should try next.
    public let nextStep: String
}

public protocol ErrorLogStore: Sendable {
    /// Persists error events ONLY. Implementations MUST redact all secrets before disk write.
    func recordError(
        operation: String,
        deviceIdentifier: String?,
        error: UserFacingError,
        diagnosticDetail: String
    ) async

    /// Enforces retention (default 14 days) and total size cap (default 10 MB).
    func pruneIfNeeded() async
}
```

### Redaction Guarantees
- `SecretValue` never exposes its underlying string in `CustomStringConvertible`, `debugDescription`, or JSON encoding.
- Before writing any line to disk, `ErrorLogStore` scrubs password/passphrase/key/token patterns and known active session secrets.
- Successful operations never invoke `recordError`.
