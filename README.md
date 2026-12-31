# AirPortExpress

A clean-room, future-proof replacement for Apple's retiring AirPort Utility, designed with a primary focus on AirPort Express hardware operating as AirPlay 2 audio receivers (such as the 2nd-generation A1392).

## Overview

Apple plans to retire the official AirPort Utility application in a future macOS release. This project aims to provide 1:1 functional parity for discovering, inspecting, configuring, and maintaining AirPort base stations—while keeping the everyday experience straightforward, uncluttered, and strictly professional.

## Key Goals

- **Native Apple Silicon (ARM64) macOS App**: Built with public Apple SDKs and a modern macOS Liquid Glass interface, without Rosetta 2, deprecated APIs, or private AirPort frameworks.
- **Cross-Platform & Network Access**: Support for macOS, Linux, and Windows, including an optional password-protected Web UI for managing AirPort devices from any browser on the local network.
- **AirPlay 2 First-Class Workflow**: Dedicated discovery, status inspection, and configuration for AirPort Express devices used as AirPlay 2 audio endpoints, including clear detection of HomeKit-managed settings.
- **Straightforward, Professional UI**: Clear visual hierarchy, plain-language labels, inline guidance, and zero emojis across every screen, alert, menu, and dialog.
- **Safe Error Handling & Logging**: Plain-language, actionable frontend error messages paired with detailed, secret-redacted backend error-only logging that automatically rotates and cleans up old entries.
- **Advanced Options (Power-User Controls)**: Isolated Advanced section exposing capabilities omitted from modern Apple AirPort Utility where supported by firmware—including SNMP monitoring, remote syslog and device log inspection, status LED behavior control, advanced wireless radio tuning, Ethernet port speed/duplex and static routing, live AirPlay 2 endpoint diagnostics, and a guarded raw configuration property inspector.

## Clean-Room & Safety Principles

All development follows the project constitution in [`.specify/memory/constitution.md`](.specify/memory/constitution.md):

- **Clean-Room Implementation**: No Apple binaries, decompiled source code, extracted proprietary assets, or `AirPort Utility.app` bundles are ever committed to this repository.
- **Non-Destructive Reference Analysis**: Local reference copies of `AirPort Utility.app` and live hardware probing remain strictly read-only.
- **Safe Device Operations**: Every mutating operation (configuration writes, restarts, firmware actions, factory resets, or raw property edits) requires explicit user confirmation and provides clear impact warnings.

## Project Documentation & Status

- **Constitution**: [`.specify/memory/constitution.md`](.specify/memory/constitution.md)
- **Feature Specification**: [`specs/001-airport-express-utility/spec.md`](specs/001-airport-express-utility/spec.md)
- **Specification Quality Checklist**: [`specs/001-airport-express-utility/checklists/requirements.md`](specs/001-airport-express-utility/checklists/requirements.md)
- **User Manual**: Planned once the application reaches a serviceable level.

### Current Status

Specification complete and validated. Ready for technical planning (`/speckit-plan`).

## Interoperability References

Community open-source research referenced strictly for interoperability understanding:

- `jackhumphries/airport-utility`
- `tdsojohn/airport-express-tools`
