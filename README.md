# Tarmac

A modern, native macOS application and cross-platform Web UI for discovering, inspecting, and configuring Apple AirPort base stations, with a primary focus on AirPort Express devices used as AirPlay 2 audio receivers (such as the 2nd-generation A1392).

## Overview

Tarmac is an open-source, clean-room replacement for Apple's AirPort Utility. It pairs a native Apple Silicon (ARM64) macOS interface built with modern Liquid Glass design with a self-contained, password-protected HTTPS Web UI (installable on mobile home screens) so you can manage your AirPort hardware from macOS, iOS, Android, Linux, Windows, or any browser on your local network.

## At a Glance

### macOS App (Native Liquid Glass)

| Summary | AirPlay 2 |
|:---:|:---:|
| ![Tarmac macOS Summary](docs/images/macos-summary.png) | ![Tarmac macOS AirPlay](docs/images/macos-airplay.png) |

| Network Layout | Firmware Maintenance |
|:---:|:---:|
| ![Tarmac macOS Network Layout](docs/images/macos-network-layout.png) | ![Tarmac macOS Firmware](docs/images/macos-firmware.png) |

### Embedded Web UI (Desktop & Mobile PWA)

![Tarmac Desktop Web UI](docs/images/web-desktop-summary.png)

| Sign In | Summary | AirPlay | Network Layout |
|:---:|:---:|:---:|:---:|
| ![Mobile Sign In](docs/images/mobile-login.png) | ![Mobile Summary](docs/images/mobile-summary.png) | ![Mobile AirPlay](docs/images/mobile-airplay.png) | ![Mobile Network Layout](docs/images/mobile-layout.png) |

> See the complete [User Manual](docs/USER_MANUAL.md) for all tabs, settings, custom TLS certificates, and background mode guides. All screenshots have personal network identifiers redacted.

## Features

- **Automatic Discovery and Direct IP Access**: Automatically discovers AirPort base stations and AirPlay 2 speakers on your local network, or connects directly by IP address ("Configure Other") across subnets.
- **AirPlay and AirPlay 2 Configuration**: Enable or disable AirPlay, rename your AirPlay speaker, set or remove speaker passwords, toggle AirPlay over WAN, and detect when settings are managed by Apple Home.
- **Full Core Configuration**: Manage Base Station identity and passwords, Internet addressing (DHCP, Static IP, PPPoE, IPv6), Wireless modes (including Wi-Fi Off for wired Ethernet setups, Client Mode, Extend, and Create), and Network routing (Bridge Mode, DHCP Only, DHCP and NAT, reservations, port mapping, and access control).
- **Auxiliary Hardware Support**: Configure USB printer sharing and WPS printer setup on AirPort Express, and Disks/File Sharing on AirPort Extreme and Time Capsule models.
- **Dual-Format Backups**: Export and import configurations in both Apple's `.baseconfig` format and a native `.apxconfig` format that preserves advanced settings.
- **Isolated Firmware Maintenance**: Dedicated firmware update and rollback area supporting local `.basebinary` files and catalog checks, with hardware model verification, integrity checks, and clear safety warnings.
- **Advanced Options**: Power-user controls separated from everyday screens, including SNMP monitoring, remote syslog forwarding, device log viewing, status LED behavior, wireless radio tuning, Ethernet speed/duplex settings, AirPlay 2 endpoint diagnostics, and a guarded raw property inspector.
- **On-Demand Visual Network Layout**: Open a standalone topology window (`Cmd+L` or the sidebar footer button) displaying your upstream Internet node, wired Ethernet vs. wireless links, status badges, and AirPlay speaker names with one-click jump to the main window.
- **Self-Contained Embedded Web UI & Custom TLS**: Launch a password-protected HTTPS Web UI directly inside the macOS `.app` bundle from Settings (default port `3232`, optional localhost-only restriction, port-conflict recovery, automatic self-signed cert, or custom PEM/PKCS#12 certificates).
- **Optional Background Mode & Login Auto-Start**: When the embedded Web UI is enabled, keep Tarmac running in the background when the main window closes, start automatically at login (open or hidden), hide the Dock icon while in the background, enforce single-instance reopen, and toggle an optional menu bar icon.
- **Cross-Platform Password-Protected Web UI**: Manage your devices from macOS, Linux, or Windows browsers over encrypted local HTTPS (with an explicit opt-in HTTP mode for reverse-proxy or localhost-only setups).
- **Standalone Cross-Platform Service & Docker Deployment**: Run `tarmac-service` as a zero-dependency native binary and OS background service on Linux (`systemd`), Windows (Service Control Manager), and macOS (`launchd`) with an interactive first-run setup helper, or deploy the multi-arch container image (`ghcr.io/senithdr/tarmac-service`) via Docker Compose.
- **Clear Error Handling**: Plain-language, actionable error messages in the interface paired with automatic, secret-redacted, error-only backend logging.

## Quick Installation and Usage

### Requirements

- **macOS App**: macOS 26 or later on Apple Silicon (`arm64`), Swift 6.0+ / Xcode 27+.
- **Standalone Service**: Precompiled native binaries require no runtime. Building from source requires Go 1.23+.
- **Docker**: Docker Engine / Desktop with Compose v2 (`linux/amd64` and `linux/arm64`).

### Standalone Service (Linux, Windows, macOS)

Download the binary for your platform (`tarmac-service-macos-arm64`, `tarmac-service-linux-amd64`, `tarmac-service-linux-arm64`, `tarmac-service-windows-amd64.exe`, or `tarmac-service-windows-arm64.exe`), rename it to `tarmac-service`, and place it on your `PATH`:

```bash
# macOS / Linux
sudo mkdir -p /usr/local/bin
sudo cp tarmac-service-macos-arm64 /usr/local/bin/tarmac-service
sudo chmod +x /usr/local/bin/tarmac-service
```

*(On Windows, rename the `.exe` to `tarmac-service.exe`, place it in a folder like `C:\Program Files\Tarmac\`, and add that folder to your system `PATH`.)*

Then run the interactive first-run setup helper to verify port availability (default `3232`), choose network exposure, set your Web UI login password, configure TLS, and optionally install the native background service:

```bash
tarmac-service setup
tarmac-service service status
tarmac-service uninstall
```

### Docker Compose

Start the container with persistent volume storage. On Linux, `network_mode: host` enables automatic mDNS discovery; on macOS/Windows Docker Desktop or routed subnets, switch to bridge mode (`ports: ["3232:3232"]`) and add base stations by IP via **Configure Other**.

```bash
docker compose -f docker/compose.yaml up -d
docker compose -f docker/compose.yaml down -v  # uninstall container and volume
```

If `TARMAC_WEB_PASSWORD` is omitted on first boot, Tarmac starts in locked browser setup mode and prompts the first visitor to create the Web UI password before any device management routes unlock.

### Download Prebuilt Releases

- **Latest Standalone Service Alpha**: [Tarmac v1.2.0-alpha](https://github.com/SenithDR/Modern-AirPort-Utility/releases/tag/v1.2.0-alpha) (Pre-release: macOS, Linux, and Windows standalone binaries + `SHA256SUMS.txt`)
- **Latest macOS Desktop App Alpha**: [Tarmac v1.1.0-alpha](https://github.com/SenithDR/Modern-AirPort-Utility/releases/tag/v1.1.0-alpha) (Pre-release: `Tarmac-1.1.0-alpha-macos-arm64.zip`)

These are early alpha builds intended for testing and feedback. Export a configuration backup before applying changes to a base station.

1. Download `Tarmac-1.1.0-alpha-macos-arm64.zip` (and optionally verify it with `Tarmac-1.1.0-alpha-macos-arm64.zip.sha256`).
2. Unzip the archive and move `Tarmac.app` to `/Applications`.
3. Because this alpha build is ad-hoc signed, remove the quarantine attribute once before opening:

```bash
xattr -dr com.apple.quarantine /Applications/Tarmac.app
```

4. Launch Tarmac and allow Local Network access when prompted by macOS.

### Build and Run on macOS

1. Clone the repository:

```bash
git clone https://github.com/SenithDR/Modern-AirPort-Utility.git
cd Modern-AirPort-Utility
```

2. Build the native macOS `.app` bundle:

```bash
./Scripts/bundle-macos-app.sh
```

3. Open the packaged application:

```bash
open build/Tarmac.app
```

### Run the Password-Protected Web UI

Start the local HTTPS Web UI server on port `8443`:

```bash
AIRPORT_WEB_PASSWORD="your-strong-password" swift run AirPortWebServer
```

To run behind a TLS reverse proxy or on localhost only without TLS, pass `--allow-http`.

### Run the Command-Line Helper

Discover AirPort base stations and AirPlay 2 speakers on your network:

```bash
swift run AirPortCLI discover
```

## Documentation

- **User Manual**: [docs/USER_MANUAL.md](docs/USER_MANUAL.md)
- **Contributing Guide**: [CONTRIBUTING.md](CONTRIBUTING.md)
- **Changelog**: [CHANGELOG.md](CHANGELOG.md)
