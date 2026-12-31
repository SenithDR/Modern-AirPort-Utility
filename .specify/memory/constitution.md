<!--
Sync Impact Report
- Version change: Template (uninitialized) → 1.0.0
- Modified principles:
  - [PRINCIPLE_1_NAME] → I. Native Apple Silicon & Future-Proof Independence
  - [PRINCIPLE_2_NAME] → II. 1:1 Functional Parity & AirPlay 2 Priority
  - [PRINCIPLE_3_NAME] → III. Modern macOS UI (Liquid Glass)
  - [PRINCIPLE_4_NAME] → IV. Clean-Room & Open-Source Legal Hygiene (NON-NEGOTIABLE)
  - [PRINCIPLE_5_NAME] → V. Non-Destructive Reference Analysis & Safe Device Operations (NON-NEGOTIABLE)
  - Added: VI. Protocol Observability & Verification
- Added sections:
  - Technical & Legal Constraints
  - Development Workflow & Quality Gates
- Removed sections: None
- Follow-up TODOs: None
-->

# AirPortExpress Constitution

## Core Principles

### I. Native Apple Silicon & Future-Proof Independence

The application MUST be built as a native ARM64 (Apple Silicon) macOS application using public, supported Apple SDKs (Swift, SwiftUI, Network.framework, and standard POSIX/system APIs). It MUST NOT depend on Rosetta 2, x86_64 binaries, deprecated macOS frameworks, or private Apple AirPort frameworks that may be removed when Apple retires AirPort Utility.

*Rationale*: Apple plans to retire the official AirPort Utility app in a future macOS release. Self-contained protocol implementations over public APIs guarantee long-term operability across future macOS versions.

### II. 1:1 Functional Parity & AirPlay 2 Priority

The application MUST aim for 1:1 functional parity with Apple's AirPort Utility for discovering, inspecting, configuring, and maintaining AirPort base stations. AirPort Express devices operating as AirPlay 2 audio receivers (e.g., AirPort Express 2nd Generation / A1392) MUST be treated as the primary, first-class target for every feature, workflow, and verification pass.

*Rationale*: Personal daily reliance on AirPort Express hardware as AirPlay 2 audio endpoints is the core motivation for the project; parity ensures no essential configuration capability is lost when the official utility is retired.

### III. Modern macOS UI (Liquid Glass)

The user interface MUST be a native macOS experience designed around the modern macOS Liquid Glass design language, using native system materials, vibrancy, depth, typography, and SwiftUI conventions rather than emulating legacy macOS chrome or wrapping web views.

*Rationale*: Preserving legacy hardware utility should not mean preserving dated UI patterns; native Liquid Glass design keeps the app cohesive with current and future macOS releases.

### IV. Clean-Room & Open-Source Legal Hygiene (NON-NEGOTIABLE)

Although built primarily for personal use, the codebase MUST be authored as a clean-room implementation suitable for open-source publication where legally permissible. Repository commits MUST NEVER include Apple binaries, decompiled Apple source code, extracted proprietary assets/icons, or `AirPort Utility.app` bundles. Protocol understanding derived from interoperability analysis MUST be documented in original specification artifacts and implemented independently from scratch.

*Rationale*: Strict clean-room discipline protects legal eligibility for open-source release and prevents accidental redistribution of copyrighted Apple material.

### V. Non-Destructive Reference Analysis & Safe Device Operations (NON-NEGOTIABLE)

The reference copy at `AirPort Utility.app` MUST remain strictly read-only and MUST NEVER be edited, patched, re-signed, or mutated. Any runtime inspection or monitoring of the working AirPort Utility application (e.g., packet capture, mDNS/Bonjour browsing, read-only process/network observation) MUST be strictly read-only and non-destructive. Configuration writes to physical AirPort Express hardware MUST require explicit user confirmation and MUST guard against bricking or unrecoverable network lockouts.

*Rationale*: Preserving an unaltered working reference app and protecting live home network/AirPlay 2 hardware from accidental misconfiguration are mandatory safety boundaries.

### VI. Protocol Observability & Verification

All device discovery, protocol parsing, serialization, and state-diff logic MUST be structured as independently testable modules with deterministic unit tests against captured/sanitized protocol fixtures. Network and device operations MUST emit structured, redactable diagnostic logs (never logging plaintext Wi-Fi passphrases or base station passwords) so parity issues can be verified without guesswork.

*Rationale*: AirPort management protocols are binary and stateful; isolated protocol tests and safe structured logging make 1:1 parity verifiable and regressions immediately catchable.

## Technical & Legal Constraints

- **Target Platform**: macOS on Apple Silicon (`arm64`) as the primary build target; pure Swift / SwiftUI implementation using public frameworks only.
- **No Private Dependencies**: Linking against private Apple frameworks (e.g., `Apple80211`, private AirPort frameworks) is prohibited.
- **Repository Hygiene**: Local reference copies (such as `AirPort Utility.app`) and raw captures containing personal network credentials MUST be excluded from version control before any commit or public push.
- **Licensing Readiness**: All first-party code and third-party dependencies MUST use compatible open-source licenses; proprietary third-party SDKs are prohibited.

## Development Workflow & Quality Gates

- **Spec-Driven Delivery**: Features MUST follow the Spec Kit workflow (specification → plan → tasks → implementation) with explicit traceability to constitution principles.
- **Read-Only Discovery First**: Before implementing any protocol command or configuration screen, behavior MUST be verified via non-destructive observation and documented in design artifacts.
- **Safety Review for Mutating Commands**: Any operation that modifies AirPort device settings, restarts a base station, or touches AirPlay 2 / Wi-Fi configuration MUST have unit test coverage for serialization/validation and an explicit user confirmation step in the UI.
- **UI Consistency Gate**: All new views MUST adhere to modern macOS Liquid Glass styling and native SwiftUI accessibility/layout standards.

## Governance

This constitution supersedes all other project practices and conventions.

- **Amendment Procedure**: Any change to these principles requires an explicit amendment to `.specify/memory/constitution.md`, documenting the rationale, updating the version number, and recording the change in the Sync Impact Report.
- **Versioning Policy**: Semantic versioning (`MAJOR.MINOR.PATCH`) applies:
  - **MAJOR**: Backward-incompatible governance changes, principle removals, or redefinitions.
  - **MINOR**: New principles or sections added, or materially expanded guidance.
  - **PATCH**: Clarifications, wording improvements, or non-semantic fixes.
- **Compliance Review**: All feature specifications, implementation plans, and code reviews MUST verify compliance with Core Principles I–VI; any exception or added complexity MUST be explicitly justified and approved by the project owner.

**Version**: 1.0.0 | **Ratified**: 2026-12-31 | **Last Amended**: 2026-12-31
