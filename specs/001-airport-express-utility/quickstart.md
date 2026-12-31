# Quickstart & Validation Guide: AirPort Express & AirPort Utility Replacement

**Feature**: `001-airport-express-utility` | **Date**: 2027-01-01

This guide documents how to validate the project end-to-end once implementation begins. See [plan.md](plan.md), [data-model.md](data-model.md), [contracts/airport-core-api.md](contracts/airport-core-api.md), and [contracts/web-ui-api.md](contracts/web-ui-api.md) for full details.

## Prerequisites
- macOS 26+ / 27+ on Apple Silicon (`arm64`) with Swift 6.4+ (`swift --version`)
- Optional live hardware for read-only verification: AirPort Express 2nd Generation (A1392) online on the local network (e.g., `Living Room Base Station` / `10.0.1.1`)
- Reference app `AirPort Utility.app` remains untouched and ignored by Git

## 1. Build & Automated Tests
```bash
swift build
swift test
```
Expected outcome:
- Clean compilation with zero private framework imports and zero warnings in `AirPortCore`.
- Passing unit tests for:
  - ACP packet framing, parsing, and property codecs against sanitized fixtures (`Tests/AirPortCoreTests/Fixtures/`)
  - `SafetyGuard` diff generation, self-lockout warnings, and single-use confirmation tokens
  - Dual-format backup round-trips (`.baseconfig` and `.apxconfig`)
  - `ErrorLogStore` error-only logging, secret redaction, 14-day retention, and 10 MB storage cap

## 2. Phase 1: Native macOS Liquid Glass App Validation
```bash
swift run AirPortExpressApp
```
Expected checks:
- **Discovery (SC-001)**: `Living Room Base Station` (`AirPort10,115`, firmware `7.8.1`) appears automatically within 10 seconds alongside its AirPlay 2 speaker `Living Room`.
- **Direct IP (FR-002)**: "Configure Other" connects cleanly using the device IP address and password.
- **Read-Only Safety (FR-004)**: Opening and inspecting Base Station, AirPlay, Wireless, Internet, Network, and Advanced views performs zero writes to the device.
- **AirPlay 2 Panel (SC-002)**: Displays enabled state, speaker name, password status, AirPlay over WAN, and HomeKit-managed indicator.
- **Liquid Glass & Tone (FR-020, SC-005)**: Navigation/toolbars use native macOS Liquid Glass chrome; content layers stay uncluttered and readable; zero emojis appear anywhere.
- **Isolated Firmware Area (FR-014)**: Firmware Update/Rollback lives in its own separate area with prominent bricking/safety warnings and requires verification + explicit confirmation.

## 3. Error Handling & Error-Only Backend Logging Validation
1. Attempt to connect with an incorrect password and with an unreachable IP (e.g., `192.0.2.250`).
2. Confirm the frontend displays concise, plain-language, actionable messages with zero stack traces, hex codes, or emojis.
3. Inspect the backend error log directory:
   - Confirm only error events are recorded (zero entries from successful discovery/inspection).
   - Confirm zero plaintext passwords or passphrases appear in any log entry.
   - Confirm pruning removes entries older than 14 days and keeps total size at or below 10 MB.

## 4. Phase 2: Cross-Platform Password-Protected HTTPS Web UI Validation
```bash
swift run AirPortWebServer
```
Expected checks:
- Unauthenticated requests to `/api/devices` return `401 Unauthorized`.
- Default listener serves HTTPS with an auto-generated or configured certificate; `--allow-http` is explicitly required for plain HTTP behind a reverse proxy or localhost-only.
- Repeated failed sign-ins trigger `429 Too Many Requests` rate limiting.
- After signing in from a browser on macOS, Linux, or Windows, the user can inspect and safely manage the AirPort Express with the same straightforward, emoji-free experience.
