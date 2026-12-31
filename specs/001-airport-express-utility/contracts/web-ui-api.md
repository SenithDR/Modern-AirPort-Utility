# Contract: Phase 2 Password-Protected HTTPS Web UI REST API

**Feature**: `001-airport-express-utility` | **Date**: 2027-01-01

Served by `AirPortWebServer` on macOS, Linux, and Windows. All endpoints except `/api/auth/login` and static sign-in assets require a valid authenticated session cookie (`HttpOnly; SameSite=Strict; Secure` when HTTPS is active).

## Transport Security Defaults
- **Default**: Local HTTPS using an auto-generated self-signed or user-supplied TLS certificate and private key.
- **Optional Override**: `--allow-http` flag for reverse-proxy or localhost-only deployments (prints a clear startup warning in stderr when used on non-loopback interfaces).

## Standard Error Envelope
Every error response returns a plain-language, emoji-free message with zero stack traces, raw protocol dumps, or secrets:

```json
{
  "error": {
    "code": "AUTH_INVALID_PASSWORD",
    "userMessage": "The base station password was not accepted.",
    "nextStep": "Check the password and try connecting again."
  }
}
```

## Authentication Endpoints
| Method | Path | Purpose | Notes |
|--------|------|---------|-------|
| `POST` | `/api/auth/login` | Authenticate with Web UI password | Sets session cookie; rate-limited (`429 Too Many Requests` on repeated failures) |
| `POST` | `/api/auth/logout` | Invalidate current session | Clears session cookie |
| `GET` | `/api/auth/session` | Return current auth state and expiry | `401 Unauthorized` when signed out |

## Device Discovery & Read-Only Inspection
| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/api/devices` | List discovered AirPort base stations |
| `POST` | `/api/devices/connect` | Connect manually by IP/hostname ("Configure Other") + password |
| `GET` | `/api/devices/{id}/summary` | Health status, firmware, warnings, connected clients |
| `GET` | `/api/devices/{id}/airplay` | AirPlay / AirPlay 2 settings and HomeKit-managed indicator |
| `GET` | `/api/devices/{id}/airplay-diagnostics` | Read-only advertised AirPlay 2 endpoint diagnostics |
| `GET` | `/api/devices/{id}/config` | Base Station, Internet, Wireless, Network, and Auxiliary Hardware config |
| `GET` | `/api/devices/{id}/advanced` | Advanced Options (SNMP, syslog, LED, radio tuning, Ethernet, static routes, redacted raw properties) |

## Guarded Mutating Endpoints
All mutating calls require a short-lived, single-use `confirmationToken` issued by `/preview-changes` (or `/firmware/verify` for firmware operations).

| Method | Path | Purpose |
|--------|------|---------|
| `POST` | `/api/devices/{id}/preview-changes` | Returns field-level diff, self-lockout warnings, and `confirmationToken` |
| `POST` | `/api/devices/{id}/apply` | Applies staged changes using `confirmationToken` (`409 Conflict` if device state changed) |
| `POST` | `/api/devices/{id}/restart` | Restarts base station using `confirmationToken` |
| `POST` | `/api/devices/{id}/restore-defaults` | Restores factory defaults using `confirmationToken` |

## Backup Export / Import
| Method | Path | Purpose |
|--------|------|---------|
| `POST` | `/api/devices/{id}/backup/export` | Body `{ "format": "baseconfig" \| "apxconfig", "sections": [...] }` |
| `POST` | `/api/devices/{id}/backup/import` | Multipart/JSON upload for full or selective restore preview |

## Isolated Firmware Maintenance
| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/api/firmware/catalog?model={modelId}` | Optional online lookup of Apple's official firmware catalog |
| `POST` | `/api/devices/{id}/firmware/verify` | Verifies model match and SHA-256 digest; returns `confirmationToken` |
| `POST` | `/api/devices/{id}/firmware/flash` | Flashes verified firmware using `confirmationToken` |
