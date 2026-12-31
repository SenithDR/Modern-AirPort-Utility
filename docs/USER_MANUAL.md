# AirPortExpress User Manual (Draft Outline)

This document serves as the structured outline for the full User Manual, ready for expansion as real-world screenshots and hardware workflows are finalized.

## 1. Getting Started
- System requirements (macOS 26+ on Apple Silicon; modern browsers for the Phase 2 Web UI)
- Installing `AirPortExpress.app` from `build/AirPortExpress.app`
- Granting local network discovery permission

## 2. Discovering and Connecting to AirPort Express
- Automatic Bonjour discovery (`_airport._tcp`, `_airplay._tcp`, `_raop._tcp`)
- Using **Configure Other** to connect directly by IP address (for example, `10.10.30.128`)
- Optional per-device password storage in macOS Keychain (opt-in only)

## 3. Managing AirPlay and AirPlay 2 Audio
- Enabling or disabling AirPlay
- Renaming the AirPlay speaker
- Setting, verifying, or clearing the AirPlay speaker password
- Understanding HomeKit-managed AirPlay 2 access restrictions

## 4. Core Network Configuration
- **Base Station**: Name, password, remote setup, time/NTP, diagnostics
- **Internet**: DHCP, Static IP, PPPoE, DNS, IPv6
- **Wireless**: Wired Ethernet-only (`Off`), Join (Client Mode), Extend, Create
- **Network**: Bridge Mode (`Off`), DHCP Only, DHCP and NAT, reservations, port mapping

## 5. Backups and Recovery
- Exporting and importing Apple interoperability backups (`.baseconfig`)
- Exporting and importing full-fidelity native backups (`.apxconfig`, preserves Advanced Options)
- Selective section restore
- Restarting a base station and restoring factory defaults

## 6. Advanced Options (Power Users)
- Read-only AirPlay 2 endpoint diagnostics
- SNMP monitoring (`syPR`) and remote syslog forwarding
- Status LED behavior control
- Wireless radio tuning (transmit power, multicast rate, interference robustness)
- Device log viewer and guarded raw property inspector

## 7. Firmware Maintenance (Isolated Area)
- Selecting a local `.basebinary` firmware file vs. checking the official catalog
- Hardware model compatibility and Adler-32 / SHA-256 integrity checks
- Safety rules to prevent power-loss or mismatched-firmware damage

## 8. Cross-Platform Password-Protected Web UI (Phase 2)
- Starting `AirPortWebServer` with HTTPS enabled by default
- Using `--allow-http` strictly behind a TLS reverse proxy or on localhost
- Signing in, session expiration, and brute-force rate limiting

## 9. Troubleshooting and Error Logs
- Understanding plain-language frontend error banners
- Location of the redacted, error-only backend log (`~/Library/Logs/AirPortExpress/errors.jsonl`)
- Automatic retention (14 days) and size cap (10 MB)
