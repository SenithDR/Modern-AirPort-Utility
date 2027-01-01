# Quickstart Validation Guide: Cross-Platform Standalone Service

**Feature**: `003-cross-platform-standalone-service` | **Date**: 2027-01-01

Use these end-to-end validation scenarios after implementation to confirm the standalone service and Docker deployment meet the specification. See [data-model.md](data-model.md) and `contracts/` for exact schemas, flags, and endpoints.

## Prerequisites

- Go 1.23+ (only to build from source; precompiled binaries require no runtime)
- Docker with Compose v2 (for container scenarios)
- An AirPort Express (2nd Generation, A1392) reachable on the local network

## Scenario 1: Interactive First-Run Setup and Port Conflict Check

1. Start a temporary listener on port `3232` to simulate a conflict.
2. Run `tarmac-service setup --data-dir /tmp/tarmac-test`.
3. **Expected**: The helper reports port `3232` is in use, prompts for a replacement port (`1024..65535`), re-verifies the new port, accepts a masked Web UI password and confirmation, generates a self-signed TLS certificate, and writes `/tmp/tarmac-test/config.json` with `0600` permissions containing only a salted `scrypt` hash.
4. Stop the temporary listener and verify `tarmac-service run --data-dir /tmp/tarmac-test` binds to the configured port and serves `GET /health` with `{"status":"ok","setupRequired":false}`.

## Scenario 2: Native Background Service Lifecycle

1. Run `tarmac-service service install --user` (or `--system` when elevated).
2. Run `tarmac-service service status`, `stop`, `start`, `restart`, and `uninstall`.
3. **Expected**: Each command exits `0` with plain-language status, the service starts automatically at boot/login while installed, and `uninstall` removes the service registration without deleting user data.

## Scenario 3: Docker Deployment and Locked Browser Setup Mode

1. Start the container with `docker compose -f docker/compose.yaml up -d` with no `TARMAC_WEB_PASSWORD` set and a fresh volume.
2. Confirm `docker compose ps` shows the container healthy in under 15 seconds.
3. Call `GET /api/devices` before setup. **Expected**: `423 Locked` (`SETUP_REQUIRED`).
4. Open the Web UI in a browser and complete the initial password setup (`POST /api/setup`).
5. **Expected**: Setup permanently locks (`POST /api/setup` now returns `403`), device management loads normally, recreating the container preserves config and backups, and `docker compose down` stops cleanly within 10 seconds.

## Scenario 4: Opt-In Device Password Persistence and Security Audit

1. Sign in to the standalone Web UI and verify all tabs (Summary, AirPlay 2, Base Station, Internet, Wireless, Network, Advanced, Firmware, Layout) work.
2. Confirm `persistDevicePasswords` defaults to `false` and no `vault.enc` exists in the data directory.
3. Toggle device password persistence on in Web UI Settings, connect to a device, and verify `vault.enc` contains only encrypted data (no plaintext password strings).
4. Toggle persistence off and verify `vault.enc` and `vault.key` are deleted.
5. Inspect `config.json` and `logs/errors.jsonl` to confirm zero plaintext passwords, zero emojis, zero em-dashes, and error-only redacted entries capped at 14 days / 10 MB.
