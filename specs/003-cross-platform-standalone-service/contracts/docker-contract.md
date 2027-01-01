# Docker Deployment Contract

**Feature**: `003-cross-platform-standalone-service` | **Date**: 2027-01-01

## Multi-Stage Image (`docker/Dockerfile`)

- **Builder stage**: `golang:1.23-alpine`, builds `CGO_ENABLED=0` static binary `/out/tarmac-service` targeting `$TARGETOS/$TARGETARCH` (`linux/amd64` and `linux/arm64`).
- **Runtime stage**: `gcr.io/distroless/static-debian12:nonroot`.
- **Exposed port**: `3232`
- **Persistent volume**: `/data` (maps to `TARMAC_DATA_DIR=/data`)
- **Entrypoint**: `["/tarmac-service", "run", "--non-interactive", "--data-dir", "/data"]`
- **Health check**: `HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 CMD ["/tarmac-service", "healthcheck", "--data-dir", "/data"]`
- **Registry publication**: `ghcr.io/<owner>/tarmac-service` (`linux/amd64`, `linux/arm64`) tagged with release version and `latest`.

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `TARMAC_DATA_DIR` | `/data` | Persistent storage root for config, TLS certs, vault, known devices, backups, and logs |
| `TARMAC_PORT` | `3232` | Listening port (`1024..65535`) |
| `TARMAC_BIND` | `0.0.0.0` | Network bind interface |
| `TARMAC_WEB_PASSWORD` | unset | Initial Web UI password (if unset and no `config.json` exists, enters locked browser setup mode) |
| `TARMAC_TLS_MODE` | `self-signed` | `self-signed`, `custom`, or `http` (reverse-proxy opt-in only) |
| `TARMAC_TLS_CERT` | unset | Path to custom PEM certificate inside container |
| `TARMAC_TLS_KEY` | unset | Path to custom PEM private key inside container |

## Compose Configuration (`docker/compose.yaml`)

- Default Linux configuration uses `network_mode: host` so multicast DNS (`_airport._tcp.local.`) automatically discovers AirPort Express base stations on the LAN (`FR-022`).
- Documented alternative uses bridge networking with `ports: ["3232:3232"]` for macOS/Windows Docker Desktop or routed subnets, where base stations are added via direct IP (`Configure Other`).
- Mounts a named volume (`tarmac-data:/data`) to preserve configuration, hashed credentials, certificates, known devices, backups, and logs across container upgrades and recreations (`FR-015`).

## Signal Handling & Shutdown

- `SIGTERM` and `SIGINT` initiate graceful shutdown:
  1. Stop accepting new HTTP/HTTPS connections.
  2. Allow in-flight requests up to 8 seconds to finish cleanly.
  3. Flush pending writes to `config.json`, `known-devices.json`, and `logs/errors.jsonl`.
  4. Exit `0` within 10 seconds total (`SC-004`).
