# CLI Contract: `tarmac-service`

**Feature**: `003-cross-platform-standalone-service` | **Date**: 2027-01-01

## Global Flags

| Flag | Default | Description |
|------|---------|-------------|
| `--data-dir <path>` | Platform default | Overrides the persistent data directory |
| `--config <path>` | `<data-dir>/config.json` | Explicit path to `config.json` |
| `--non-interactive` | `false` | Disables all terminal prompts even if a TTY is attached |

Platform default data directories:
- Linux: `/var/lib/tarmac-service` (system) or `~/.local/share/tarmac-service` (user)
- macOS: `/Library/Application Support/TarmacService` (system) or `~/Library/Application Support/TarmacService` (user)
- Windows: `%ProgramData%\TarmacService` (system) or `%LocalAppData%\TarmacService` (user)

## Commands

### `tarmac-service setup`
Runs the interactive first-run configuration helper (also triggered automatically when `tarmac-service run` is launched interactively with no `config.json`).

Interactive steps:
1. Check availability of default port `3232` by attempting a local bind.
   - If free, offer `3232` as the default.
   - If occupied, print a plain-language conflict message, prompt for a replacement port (`1024..65535`), and re-verify until a free port is confirmed.
2. Prompt for network exposure: LAN access (`0.0.0.0`) or localhost only (`127.0.0.1`).
3. Prompt for Web UI login password and confirmation using masked terminal input (`golang.org/x/term`). Reject empty, shorter than 8 characters, or mismatched entries.
4. Prompt for TLS mode:
   - Automatic self-signed certificate (default)
   - Custom PEM certificate and private key (validated as a readable matching pair before accepting)
   - Plain HTTP (displays a clear warning recommending use only behind a TLS-terminating reverse proxy or on localhost)
5. Save `config.json` with `0600` permissions while preserving existing `known-devices.json`, `backups/`, and `logs/`.
6. Print the resulting Web UI URL and offer to install and start the OS background service.

### `tarmac-service run`
Starts the Web UI server in the foreground.
- Loads `config.json` (if present) and applies `TARMAC_*` environment variable overrides.
- If no TTY is attached and no password is configured, starts in locked browser setup mode (`FR-012`) instead of blocking on stdin.
- If custom TLS certificate/key fails validation, logs the error and exits with status `2` (never silently falls back to HTTP).
- If the configured port is already occupied, logs a clear error naming the port and exits with status `3`.
- Handles `SIGINT` and `SIGTERM` gracefully with a 10-second shutdown deadline.

### `tarmac-service service <action>`
Actions: `install`, `start`, `stop`, `restart`, `status`, `uninstall`.
Flags for `install`/`uninstall`/`status`: `--system` (system-wide, default when privileged) or `--user` (user-level fallback when unprivileged).

- `install`: Writes native service unit (`systemd`, Windows SCM, or `launchd`), enables boot/login auto-start, and configures restart-on-failure. If system-level permissions are missing and `--system` was not forced, either falls back to user scope (Linux/macOS) or prints clear elevation instructions without leaving partial state.
- `start` / `stop` / `restart`: Controls the registered service idempotently.
- `status`: Prints plain-language service state (`installed`, `scope`, `running`, `autoStart`) with zero secrets.
- `uninstall`: Stops and removes the service registration while preserving user data in `--data-dir`.

### `tarmac-service uninstall`
Flags: `--purge-data`, `--remove-binary`, `--yes` (`-y`), `--system`, `--user`.
- Always stops and removes the registered OS background service first.
- When run interactively without `--yes`, prompts whether to also delete `--data-dir` (default No) and whether to delete the `tarmac-service` binary (default No).
- When run non-interactively with `--purge-data` or `--remove-binary`, requires `--yes` to confirm destructive removal.
- On Windows, prints a manual `del` instruction for removing the running executable after exit.

### `tarmac-service reset-password`
Prompts interactively (masked) for a new Web UI login password (minimum 8 characters) and confirmation, updates `webPasswordHash` and `webPasswordSalt` in `config.json`, and keeps all other settings intact.

### `tarmac-service healthcheck`
Performs a local HTTP/HTTPS request against `/health` on the configured port (accepting the local self-signed certificate for loopback checks). Exits `0` if healthy, `1` otherwise. Designed for Docker `HEALTHCHECK`.

### `tarmac-service version`
Prints the binary version, OS, and architecture.

## Exit Codes

| Code | Meaning |
|------|---------|
| `0` | Success / healthy |
| `1` | General error or unhealthy check |
| `2` | Invalid configuration or TLS certificate failure |
| `3` | Port already in use |
| `4` | Insufficient privileges for requested service scope |

All CLI output is plain language, professional, free of emojis, and contains no em-dashes or raw stack traces (`FR-020`).
