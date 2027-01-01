# HTTP API Contract: Standalone Service Web UI

**Feature**: `003-cross-platform-standalone-service` | **Date**: 2027-01-01

## Authentication and Setup Lock

- Session cookie: `apx_session` (`HttpOnly; SameSite=Strict`; includes `Secure` when TLS is enabled).
- Idle session timeout: 30 minutes (`1800s`).
- Rate limiting: 5 failed login attempts per IP within 5 minutes triggers a 5-minute lockout (`429 Too Many Requests`).
- **Locked First-Run Setup Mode (`FR-012`)**: While `webPasswordHash` is empty, `setupRequired` is `true`. All protected API routes return `423 Locked` with error code `SETUP_REQUIRED` until `POST /api/setup` succeeds. Once a password hash is stored, `POST /api/setup` permanently returns `403 Forbidden` (`SETUP_ALREADY_COMPLETED`).

## Error Envelope

All non-2xx JSON responses use the consistent user-friendly format:

```json
{
  "error": {
    "code": "SETUP_REQUIRED",
    "userTitle": "Initial Setup Required",
    "userMessage": "Create a Web UI password before accessing device management.",
    "nextStep": "Complete the first-run setup form in your browser."
  }
}
```

## Public / Unauthenticated Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/health` | Readiness probe returning `{"status":"ok","setupRequired":<bool>}`. Never leaks device info, credentials, or diagnostics (`FR-016`). |
| `GET` | `/api/setup/status` | Returns `{"setupRequired":<bool>,"tlsMode":"..."}`. |
| `POST` | `/api/setup` | Accepts `{"password":"...","confirmPassword":"..."}`. Available only when `setupRequired == true`. Validates non-empty match (minimum 8 characters), stores `scrypt` hash + salt, locks setup permanently, and sets session cookie. |
| `POST` | `/api/auth/login` | Accepts `{"password":"..."}`, sets `apx_session` cookie on success. |
| `POST` | `/api/auth/logout` | Invalidates session and clears cookie. |
| `GET` | `/api/auth/session` | Returns `{"authenticated":<bool>,"setupRequired":<bool>}`. |
| `GET` | `/`, `/index.html`, `/manifest.webmanifest`, `/sw.js`, `/icon.png`, `/apple-touch-icon.png`, `/icon.svg` | Embedded Liquid Glass Web UI and PWA assets. |

## Protected Endpoints (Full Parity with `AirPortWebCore`)

Require valid `apx_session` cookie and `setupRequired == false`:

| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/api/devices` | List discovered and known AirPort devices. |
| `GET` | `/api/topology` | Network layout topology nodes and links. |
| `POST` | `/api/devices/connect` | Direct-IP connect and authenticate (`Configure Other`). |
| `GET` | `/api/devices/:id/state` | Full device snapshot (Summary, AirPlay 2, Base Station, Internet, Wireless, Network, Advanced). |
| `POST` | `/api/devices/:id/stage` | Stage structured configuration changes. |
| `POST` | `/api/devices/:id/stage-raw` | Stage an advanced/raw ACP property edit. |
| `POST` | `/api/devices/:id/preview-changes` | Return human-readable diff of staged changes. |
| `POST` | `/api/devices/:id/apply` | Commit staged changes to the device (requires explicit user confirmation flag). |
| `POST` | `/api/devices/:id/restart` | Restart base station. |
| `POST` | `/api/devices/:id/restore-defaults` | Factory reset base station. |
| `POST` | `/api/devices/:id/backup/export` | Export `.baseconfig` or `.apxconfig` backup. |
| `GET` | `/api/firmware/catalog` | Fetch official firmware catalog entries. |
| `POST` | `/api/devices/:id/firmware/verify-catalog` | Download and strictly verify a catalog `.basebinary`. |
| `POST` | `/api/devices/:id/firmware/verify-upload` | Upload (16 MB max) and strictly verify a local `.basebinary`. |
| `POST` | `/api/devices/:id/firmware/flash` | Flash a previously verified `.basebinary` image. |

## Standalone Service Settings Endpoints

Require valid `apx_session` cookie and `setupRequired == false`:

| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/api/settings/service` | Returns `{"port":3232,"bindAddress":"...","tlsMode":"...","tlsCertSubject":"...","tlsCertExpiresAt":"...","persistDevicePasswords":false,"storedDevicePasswordCount":0,"version":"...","restartRequired":false}`. Never returns password values or hashes. |
| `POST` | `/api/settings/service` | Updates `port` (`1024..65535`), `bindAddress`, `tlsMode`, `tlsCertPath`, and `tlsKeyPath` in `config.json` (validating custom PEM certificate/key pairs before saving). Returns `{"saved":true,"restartRequired":<bool>}` for listener changes. |
| `POST` | `/api/settings/password` | Accepts `{"currentPassword":"...","newPassword":"...","confirmPassword":"..."}`. Verifies current password, enforces minimum 8 characters and confirmation match, and updates `webPasswordHash` and `webPasswordSalt` in `config.json`. |
| `POST` | `/api/settings/device-passwords` | Accepts `{"persistDevicePasswords":<bool>}`. Persists toggle in `config.json`. When enabled, creates/unlocks `vault.enc` for future/active session device passwords. When disabled, removes `vault.enc` and `vault.key` immediately (`FR-023`). |
| `DELETE` | `/api/settings/device-passwords` | Immediately deletes all stored encrypted device passwords without changing the toggle setting. |
