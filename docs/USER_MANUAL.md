# Tarmac User Manual

Tarmac is a native macOS Apple Silicon (`arm64`) application and self-contained responsive Web UI for discovering, inspecting, and configuring Apple AirPort base stations, with first-class support for AirPort Express (2nd Generation, A1392) devices used as AirPlay 2 audio receivers.

> Note: All screenshots in this manual have personal network identifiers (device names, speaker names, hostnames, IP addresses, MAC addresses, SSIDs, and time zones) redacted.

## Table of Contents

1. [Getting Started](#1-getting-started)
2. [Discovering and Connecting to AirPort Express](#2-discovering-and-connecting-to-airport-express)
3. [Visual Network Layout](#3-visual-network-layout)
4. [Managing AirPlay and AirPlay 2 Audio](#4-managing-airplay-and-airplay-2-audio)
5. [Core Network Configuration](#5-core-network-configuration)
6. [Auxiliary Hardware (Printers and Disks)](#6-auxiliary-hardware-printers-and-disks)
7. [Backups and Recovery](#7-backups-and-recovery)
8. [Advanced Options (Power Users)](#8-advanced-options-power-users)
9. [Firmware Maintenance (Isolated Area)](#9-firmware-maintenance-isolated-area)
10. [Embedded Web UI and Mobile Home Screen App](#10-embedded-web-ui-and-mobile-home-screen-app)
11. [Custom TLS Certificates](#11-custom-tls-certificates)
12. [Background Mode and Launch at Login](#12-background-mode-and-launch-at-login)
13. [Troubleshooting and Error Logs](#13-troubleshooting-and-error-logs)
14. [Standalone Cross-Platform Service and Docker Deployment](#14-standalone-cross-platform-service-and-docker-deployment)

---

## 1. Getting Started

### System Requirements
- **macOS App**: macOS 26 or later on Apple Silicon (`arm64`).
- **Web UI**: Any modern desktop or mobile browser (Safari, Chrome, Firefox, Edge) on macOS, iOS, iPadOS, Linux, or Windows.

### Installing Tarmac
1. Download the latest release zip (`Tarmac-1.1.0-alpha-macos-arm64.zip`) from the [GitHub Releases](https://github.com/SenithDR/Modern-AirPort-Utility/releases) page, or build from source with `./Scripts/bundle-macos-app.sh`.
2. Move `Tarmac.app` to `/Applications`.
3. Because alpha builds are ad-hoc signed, remove the macOS quarantine flag once:

```bash
xattr -dr com.apple.quarantine /Applications/Tarmac.app
```

4. Launch **Tarmac** and grant **Local Network** permission when prompted so it can discover AirPort base stations on your network.

---

## 2. Discovering and Connecting to AirPort Express

When Tarmac opens, it automatically discovers AirPort base stations and AirPlay 2 speakers on your local network over Bonjour (`_airport._tcp`, `_airplay._tcp`, `_raop._tcp`).

![Tarmac Summary View on macOS](images/macos-summary.png)

- **Sidebar List**: Displays each discovered base station with its status (`Online`, `Attention Required`, `Offline`, or `Unsupported Model`) and a `Connected` badge once authenticated.
- **Configure Other**: Click **Configure Other** in the bottom-left sidebar footer (or press `Cmd+Shift+O`) to connect directly by IP address or hostname across subnets.
- **Remembering Passwords**: Check **Remember password in Keychain for this device** to opt into saving the base station password in the macOS Keychain for automatic sign-in on future launches. You can clear all saved passwords at any time from **Tarmac Settings**.
- **Refresh**: Click the refresh button in the sidebar footer (or press `Cmd+R`) to re-scan the network.

---

## 3. Visual Network Layout

Click the **Network Layout** button in the sidebar footer (or press `Cmd+L`) to open a standalone visual topology window that can stay open alongside the main window.

![Tarmac Network Layout Window on macOS](images/macos-network-layout.png)

- **Upstream Node**: Shows your Internet / upstream router connection at the top.
- **Link Indicators**: Solid green lines indicate wired Ethernet connections; dashed blue lines indicate wireless links.
- **Interactive Inspection**: Click any base station node to view a quick popover with its IP address, firmware version, AirPlay speaker name, and connection type, with an **Open in Main Window** button to jump directly to its settings.

---

## 4. Managing AirPlay and AirPlay 2 Audio

Select the **AirPlay** tab from the top toolbar to configure audio receiver settings.

![Tarmac AirPlay and AirPlay 2 Settings on macOS](images/macos-airplay.png)

- **Enable AirPlay**: Turn AirPlay and AirPlay 2 streaming on or off.
- **AirPlay Speaker Name**: Set the name shown in the AirPlay output menu on Macs, iPhones, iPads, and Apple TVs.
- **Enable AirPlay over WAN**: Allow AirPlay audio traffic across the WAN port when needed.
- **Speaker Password**: Optionally set, verify, or remove a password required to stream audio to this speaker.
- **HomeKit Notice**: If the device is managed by Apple Home, Tarmac displays an informational notice reminding you to adjust access restrictions in the Home app.

Always click **Review Changes** in the bottom footer bar to preview the exact before/after values before applying updates.

---

## 5. Core Network Configuration

### Base Station
Manage the device name, administrator password, remote setup over WAN, Keychain password persistence, IANA time zone (dropdown with GMT offsets, defaulting to your Mac's time zone), NTP time server, and diagnostics preference.

![Tarmac Base Station Settings on macOS](images/macos-base-station.png)

### Internet
Configure how the base station obtains an IP address (`DHCP (Automatic)`, `Static IP`, or `PPPoE`), custom DNS servers, optional domain name, and IPv6 mode (`Automatically`, `Manually`, or `Link-Local Only`).

![Tarmac Internet Settings on macOS](images/macos-internet.png)

### Wireless
Choose `Off (Ethernet Only)` for wired AirPlay 2 setups, or `Join`, `Extend`, or `Create` to operate over Wi-Fi. When enabled, configure SSID, security mode, passphrase, hidden network, and optional 5 GHz / guest network settings.

![Tarmac Wireless Settings on macOS](images/macos-wireless.png)

### Network
Choose `Off (Bridge Mode)` when connected behind your main router, or `DHCP Only` / `DHCP and NAT` when routing. View counts of DHCP reservations, port mappings, and access control entries, and toggle NAT-PMP and IGMP snooping.

![Tarmac Network Settings on macOS](images/macos-network.png)

---

## 6. Auxiliary Hardware (Printers and Disks)

Select the **Hardware** tab to view model-specific hardware controls. On AirPort Express (A1392), you can enable USB printer sharing over Bonjour and WPS printer setup. Disk and file sharing options appear on AirPort Extreme and Time Capsule models.

![Tarmac Hardware Options on macOS](images/macos-hardware.png)

---

## 7. Backups and Recovery

From the **Summary** tab footer bar:
- **Export Backup**: Save configurations in either **Apple Interoperability (`.baseconfig`)** or **Tarmac Full Fidelity (`.apxconfig`)**, which also preserves Advanced Options.
- **Import Backup**: Restore settings from a saved backup file with section selection.
- **Restart Base Station**: Safely restart the device after confirming.
- **Restore Defaults**: Erase all settings and return the base station to factory defaults after confirming.

Always export a backup before applying major network changes or firmware updates.

---

## 8. Advanced Options (Power Users)

The **Advanced** tab separates power-user controls omitted from modern Apple AirPort Utility from everyday screens.

![Tarmac Advanced Options on macOS](images/macos-advanced.png)

- **AirPlay 2 Endpoint Diagnostics**: Live read-only Bonjour status for the speaker.
- **SNMP Monitoring**: Enable or disable SNMP, update the community string, and control WAN access.
- **Remote Syslog and Status LED**: Forward logs to a remote syslog server and set the front status LED behavior (`Standard`, `Flash on Activity`, or `Off`).
- **Wireless Radio Tuning and Ethernet**: Adjust transmit power, multicast rate, interference robustness, and Ethernet speed/duplex.
- **Raw Configuration Property Inspector**: Expand the full-row clickable inspector to view all known 4-character ACP properties with plain-English labels, descriptions, and masked sensitive values.

---

## 9. Firmware Maintenance (Isolated Area)

Firmware operations are isolated in their own tab with explicit safety warnings to prevent accidental damage.

![Tarmac Firmware Maintenance on macOS](images/macos-firmware.png)

- **Check Official Catalog**: Loads Apple's official firmware list filtered for your base station's hardware model, showing `Newest`, `Installed`, `Update`, `Reflash`, and `Downgrade` badges.
- **Select Local Firmware File**: Choose a local `.basebinary` image using the native macOS file picker.
- **Strict Verification**: Every catalog download and local file is verified against Apple's `APPLE-FIRMWARE` binary header, embedded hardware product ID, and full-file Adler-32 checksum. Non-firmware files, wrong-model images, and corrupted files are strictly rejected before flashing.
- **Never disconnect power** while updating or reflashing firmware.

---

## 10. Embedded Web UI and Mobile Home Screen App

Tarmac includes a self-contained, password-protected HTTPS Web UI built directly into the macOS app with zero external binaries or Terminal commands required.

### Starting the Embedded Web UI
1. Open **Tarmac Settings** (sidebar gear icon or `Cmd+,`).
2. Under **Embedded Web UI**, set and save a **Web UI Password** (required before starting).
3. Keep the default port **`3232`** (or enter any free port between `1024` and `65535` if `3232` is already in use).
4. Optionally enable **Restrict access to this Mac only (`127.0.0.1`)** if you do not want other LAN devices to connect.
5. Toggle **Enable embedded Web UI** on and click **Start**. Use **Copy URL** or **Open in Browser** to connect.

![Tarmac Settings: General, Appearance, and Embedded Web UI](images/macos-settings-general-webui.png)

### Desktop Web Console

![Tarmac Embedded Web UI on Desktop](images/web-desktop-summary.png)

### Responsive Mobile Web App (Add to Home Screen)
The Web UI adapts automatically to phones and tablets with touch-friendly Liquid Glass controls, a slide-over device drawer, full feature parity across every tab, editable raw ACP parameters, and firmware verification.

To install it as a standalone app on iPhone or iPad:
1. Open the Tarmac Web UI URL (`https://<your-mac-ip>:3232`) in Safari.
2. Tap **Share** -> **Add to Home Screen**.
3. Ensure **Open as Web App** is enabled and tap **Add**.

| Sign In | Summary | AirPlay |
|:---:|:---:|:---:|
| ![Mobile Login](images/mobile-login.png) | ![Mobile Summary](images/mobile-summary.png) | ![Mobile AirPlay](images/mobile-airplay.png) |

| Internet | Wireless | Raw Inspector |
|:---:|:---:|:---:|
| ![Mobile Internet](images/mobile-internet.png) | ![Mobile Wireless](images/mobile-wireless.png) | ![Mobile Raw Inspector](images/mobile-raw-inspector.png) |

| Firmware | Network Layout |
|:---:|:---:|
| ![Mobile Firmware](images/mobile-firmware.png) | ![Mobile Network Layout](images/mobile-layout.png) |

---

## 11. Custom TLS Certificates

![Tarmac Settings: TLS Certificate and Background Mode](images/macos-settings-tls-background.png)

By default, the embedded Web UI serves HTTPS using an automatically generated local self-signed P-256 certificate. To use your own certificate:
1. Open **Tarmac Settings** -> **TLS Certificate**.
2. Choose either **Custom PEM Pair** (`.crt`/`.pem` certificate + `.key`/`.pem` private key) or **Custom PKCS#12 Bundle** (`.p12`/`.pfx` with optional import passphrase).
3. Click **Validate & Apply**. Tarmac checks file readability, format, expiration, and public/private key matching, displays the subject and expiration date, and restarts the server cleanly.
4. Click **Revert to Automatic** at any time to restore the built-in self-signed certificate.

---

## 12. Background Mode and Launch at Login

Background execution controls are available **only when the embedded Web UI is enabled** (turning the Web UI off automatically disables background persistence, hides the menu bar icon, and unregisters launch at login).

- **Keep running in background when window closes**: Keeps the embedded Web UI reachable after closing the main window.
- **Start automatically at login**: Registers Tarmac as a macOS login item (reports clearly if approval is needed in **System Settings > General > Login Items**).
- **On login launch**: Choose **Open main window** or **Start hidden in background**.
- **Show menu bar icon when running in background**: Displays a custom Tarmac silhouette icon in the macOS menu bar with quick status, **Open Tarmac**, **Copy/Open Web UI URL**, **Start/Stop Web UI**, and **Quit Tarmac**.
- **Single Instance and Dock Icon**: The Dock icon hides automatically while Tarmac runs in the background with no open windows. Reopening Tarmac from Spotlight, Applications, or Finder brings the existing running instance forward instead of opening a duplicate.

---

## 13. Troubleshooting and Error Logs

- **Plain-Language Error Banners**: All errors appear in high-visibility tinted banners at the top of the window without shifting content behind the titlebar.
- **Redacted Error-Only Logs**: Diagnostic error details are written exclusively to `~/Library/Logs/AirPortExpress/errors.jsonl` (click **Reveal in Finder** in **Tarmac Settings**). Passwords, passphrases, and private keys are always redacted. Logs automatically prune after 14 days or 10 MB.
- **Local Network Permission**: If no base stations appear, check **System Settings > Privacy & Security > Local Network** and ensure **Tarmac** is enabled.


---

## 14. Standalone Cross-Platform Service and Docker Deployment

For Linux, Windows, macOS, or headless home-server deployments without the macOS desktop app, use `tarmac-service`.

### Native Binary and Interactive First-Run Setup
1. Download the binary for your OS and architecture (`tarmac-service-macos-arm64`, `tarmac-service-linux-amd64`, `tarmac-service-linux-arm64`, `tarmac-service-windows-amd64.exe`, or `tarmac-service-windows-arm64.exe`), or build all targets with `./Scripts/build-standalone.sh`.
2. Rename the binary to `tarmac-service` and move it onto your `PATH` so you can run the short `tarmac-service` command from any terminal:

```bash
# macOS (Apple Silicon)
sudo mkdir -p /usr/local/bin
sudo cp tarmac-service-macos-arm64 /usr/local/bin/tarmac-service
sudo chmod +x /usr/local/bin/tarmac-service
```

```bash
# Linux (replace amd64 with arm64 on ARM boards/servers)
sudo mkdir -p /usr/local/bin
sudo cp tarmac-service-linux-amd64 /usr/local/bin/tarmac-service
sudo chmod +x /usr/local/bin/tarmac-service
```

On Windows, rename `tarmac-service-windows-amd64.exe` (or `arm64`) to `tarmac-service.exe`, place it in a folder such as `C:\Program Files\Tarmac\`, and add that folder to your system `PATH`.

*(If you already installed the service under the longer platform filename, run `service uninstall` using the old binary first, then run `tarmac-service service install` from the renamed path.)*

3. Run the interactive setup helper:

```bash
tarmac-service setup
```

The helper verifies whether default port `3232` is available (and prompts for another port between `1024` and `65535` if occupied), selects LAN (`0.0.0.0`) or localhost-only (`127.0.0.1`) exposure, sets and confirms your Web UI login password (minimum 8 characters, stored as a salted `scrypt` hash), configures TLS mode (automatic self-signed, custom PEM certificate/key, or opt-in plain HTTP for TLS-terminating reverse proxies), saves `config.json` with owner-only permissions, and offers to install the native background service.

### Native Background Service Commands
```bash
tarmac-service service install   # add --user for unprivileged Linux/macOS scope
tarmac-service service status
tarmac-service service start
tarmac-service service stop
tarmac-service service restart
tarmac-service service uninstall
```

### Standalone Web UI Settings
Unlike the macOS desktop app (which places preferences in its native Settings window), the standalone Web UI includes a dedicated **Settings** button in the top bar. From Settings you can update the listening port, bind scope, and TLS mode, inspect the active certificate subject and expiry, change the Web UI login password, toggle **Remember base station passwords (encrypted at rest)** (off by default; disables and deletes the encrypted vault when turned off), and clear stored device passwords.

### Uninstalling the Standalone Service
To remove the background service and optionally delete your stored data and binary interactively:

```bash
tarmac-service uninstall
```

For scripted/non-interactive full removal:

```bash
tarmac-service uninstall --purge-data --remove-binary --yes
```

On Windows, the service and data are removed automatically and the command prints a `del` command to delete the locked `.exe` after exit.

### Docker and Compose Deployment
```bash
docker compose -f docker/compose.yaml up -d
```

- **Host networking (Linux default)**: `network_mode: host` enables automatic mDNS/Bonjour discovery of AirPort Express base stations on your local network.
- **Bridge networking (macOS/Windows Docker Desktop or routed subnets)**: Comment out `network_mode: host` and uncomment `ports: ["3232:3232"]` in `docker/compose.yaml`. Because mDNS does not cross the container bridge, connect to base stations by IP using **Configure Other** in the Web UI.
- **First-run password**: Set `TARMAC_WEB_PASSWORD` in `docker/compose.yaml` or omit it to use locked first-run browser setup mode. Device management routes return `423 Locked` until the first visitor sets a password.
- **Persistent volume**: All configuration, hashed credentials, TLS certificates, optional encrypted device passwords, known devices, backups, and error logs live in `/data` (`tarmac-data:/data`).
