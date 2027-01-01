# Quickstart Validation Guide: Visual Network Layout, Embedded Web UI, Custom TLS, and Background Mode

**Feature**: `002-topology-webui-background`  
**Date**: 2027-01-01

## Prerequisites

- macOS 26+ on Apple Silicon (`arm64`)
- Xcode 27+ (`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`)
- Optional: a local test PEM cert/key pair and a `.p12` bundle generated with `openssl`

## 1. Automated Tests & Self-Contained Build

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer ./Scripts/bundle-macos-app.sh
```

Expected:
- All tests in `AirPortCoreTests` and `AirPortWebServerTests` pass (including new tests for `NetworkTopologyNode` derivation, port validation, PEM/PKCS#12 certificate validation, and Web UI gating).
- `build/Tarmac.app` links only public Apple frameworks and contains no separate `AirPortWebServer` helper executable inside `Contents/`.

## 2. Validate User Story 1: Standalone Network Layout Window

1. Launch `open build/Tarmac.app`.
2. Click **Network Layout** (or press `Cmd+L`).
3. Verify a separate standalone window opens alongside the main window.
4. Verify the Internet/upstream node connects to discovered AirPort base stations with distinct wired (solid) vs. wireless (dashed) links, status badges, model labels, and AirPlay speaker names.
5. Click a device node and verify the summary popover appears; click **Open in Main Window** and confirm the main window selects that device and comes to the front.

## 3. Validate User Story 2: Embedded Web UI on Port 3232 & Conflict Recovery

1. Open **Settings** -> **Embedded Web UI**.
2. Verify default port is `3232` and **Restrict access to this Mac only** is off by default (`0.0.0.0`).
3. Try starting without a password: verify startup is blocked with a clear prompt.
4. Set a Web UI password and enable the Web UI. Verify status shows **Running** with `https://<ip>:3232` and open it in a browser.
5. Occupy port `3232` temporarily (e.g., `python3 -m http.server 3232`), attempt to start/restart Tarmac's Web UI on `3232`, and verify a clear port-conflict message appears.
6. Change the port to `3233`, restart, and verify the Web UI runs cleanly at `https://<ip>:3233`.

## 4. Validate User Story 3: Custom TLS Certificates (PEM & PKCS#12)

1. In **Settings** -> **Embedded Web UI** -> **TLS Certificate**, switch from **Automatic Self-Signed** to **Custom PEM Pair**.
2. Select a mismatched or corrupted file pair and verify rejection with a plain-language error while keeping the previous working certificate active.
3. Select a valid matching `.crt`/`.key` pair and verify subject/common name and expiration date appear and HTTPS serves with the new certificate.
4. Switch to **Custom PKCS#12 Bundle**, select a `.p12` file with its passphrase, and verify validation and metadata display.
5. Revert to **Automatic Self-Signed** and confirm HTTPS continues working.

## 5. Validate User Story 4: Background Mode, Auto-Start, Single Instance, and Web UI Gating

1. Disable the embedded Web UI and verify **Keep running in background**, **Start automatically at login**, startup visibility, and **Show menu bar icon** controls are disabled with an explanatory note.
2. Enable the embedded Web UI, enable **Keep running in background**, **Start automatically at login** (choose **Start hidden in background**), and **Show menu bar icon**.
3. Close the main window. Confirm Tarmac's Dock icon hides, the menu bar icon appears, and the Web UI stays reachable at `https://<ip>:3232`.
4. Toggle **Show menu bar icon** off, close the main window again, then reopen Tarmac from Spotlight. Verify the existing background instance brings its main window forward (only one Tarmac process in Activity Monitor) without interrupting the Web UI.
5. Turn off the embedded Web UI and confirm background mode stops, the menu bar icon disappears, and login item registration is removed.
