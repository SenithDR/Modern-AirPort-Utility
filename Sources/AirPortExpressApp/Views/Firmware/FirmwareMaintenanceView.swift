import SwiftUI
import AppKit
import UniformTypeIdentifiers
import AirPortCore

public struct FirmwareMaintenanceView: View {
    public let station: AirPortBaseStation
    public let isAuthenticated: Bool
    public let verification: FirmwareVerificationResult?
    public let catalogPackages: [FirmwarePackage]
    public let selectedPackage: FirmwarePackage?
    public let isLoadingCatalog: Bool
    public let isDownloadingFirmware: Bool
    public let catalogStatusMessage: String?
    public let onCheckCatalog: () -> Void
    public let onSelectCatalogPackage: (FirmwarePackage) -> Void
    public let onSelectLocalFileURL: (URL) -> Void
    public let onFlashConfirmed: () -> Void

    @State private var acknowledgedBrickingRisk: Bool = false

    public init(
        station: AirPortBaseStation,
        isAuthenticated: Bool,
        verification: FirmwareVerificationResult?,
        catalogPackages: [FirmwarePackage] = [],
        selectedPackage: FirmwarePackage? = nil,
        isLoadingCatalog: Bool = false,
        isDownloadingFirmware: Bool = false,
        catalogStatusMessage: String? = nil,
        onCheckCatalog: @escaping () -> Void,
        onSelectCatalogPackage: @escaping (FirmwarePackage) -> Void,
        onSelectLocalFileURL: @escaping (URL) -> Void,
        onFlashConfirmed: @escaping () -> Void
    ) {
        self.station = station
        self.isAuthenticated = isAuthenticated
        self.verification = verification
        self.catalogPackages = catalogPackages
        self.selectedPackage = selectedPackage
        self.isLoadingCatalog = isLoadingCatalog
        self.isDownloadingFirmware = isDownloadingFirmware
        self.catalogStatusMessage = catalogStatusMessage
        self.onCheckCatalog = onCheckCatalog
        self.onSelectCatalogPackage = onSelectCatalogPackage
        self.onSelectLocalFileURL = onSelectLocalFileURL
        self.onFlashConfirmed = onFlashConfirmed
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Firmware Maintenance")
                        .font(.title2.weight(.semibold))
                    Text("Isolated area for firmware updates, reflashes, and rollbacks. Current version: \(station.firmwareVersion).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "exclamationmark.octagon.fill")
                        .font(.title2)
                        .foregroundStyle(.red)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Warning: Power Loss or Mismatched Firmware Can Damage This Device")
                            .font(.subheadline.weight(.semibold))
                        Text("Never unplug your AirPort base station during a firmware update or rollback. Export a configuration backup before proceeding. Only flash firmware verified for \(station.modelDisplayName).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(.red.opacity(0.35), lineWidth: 1)
                )

                GroupBox("Firmware Source") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Button("Select Local Firmware File...") {
                                openLocalFirmwarePanel()
                            }
                            .buttonStyle(.bordered)
                            .disabled(isDownloadingFirmware)

                            Button {
                                onCheckCatalog()
                            } label: {
                                if isLoadingCatalog {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Text("Check Official Catalog")
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(isLoadingCatalog || isDownloadingFirmware)
                            Spacer()
                        }

                        if let catalogStatusMessage {
                            Text(catalogStatusMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(8)
                }

                if !catalogPackages.isEmpty {
                    GroupBox("Official Apple Firmware Catalog (\(station.modelDisplayName))") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Select a version below to download and verify it before installing or reflashing.")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            ForEach(catalogPackages) { pkg in
                                let isSelected = selectedPackage?.id == pkg.id
                                Button {
                                    onSelectCatalogPackage(pkg)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .font(.title3)
                                            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)

                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 8) {
                                                Text("Version \(pkg.version)")
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundStyle(.primary)
                                                if pkg.isNewest {
                                                    badge("Newest", color: .green)
                                                }
                                                if pkg.version == station.firmwareVersion {
                                                    badge("Installed", color: .blue)
                                                }
                                                badge(actionLabel(for: pkg.version), color: .secondary)
                                            }
                                            Text(formattedSize(pkg.sizeBytes))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }

                                        Spacer()

                                        if isSelected && isDownloadingFirmware {
                                            HStack(spacing: 6) {
                                                ProgressView()
                                                    .controlSize(.small)
                                                Text("Verifying...")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        isSelected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.03),
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(isSelected ? Color.accentColor.opacity(0.55) : Color.clear, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(isDownloadingFirmware)
                            }
                        }
                        .padding(8)
                    }
                }

                if isDownloadingFirmware && catalogPackages.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Downloading and verifying firmware...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if let verification {
                    GroupBox("Verification Result") {
                        VStack(alignment: .leading, spacing: 6) {
                            if let selectedPackage {
                                Text("Selected Version: \(selectedPackage.version)")
                                    .font(.subheadline.weight(.medium))
                            }
                            Label(
                                verification.isModelCompatible ? "Hardware model matches" : "Hardware model mismatch",
                                systemImage: verification.isModelCompatible ? "checkmark.circle" : "xmark.circle"
                            )
                            Label(
                                verification.isIntegrityVerified ? "File integrity verified" : "File integrity check failed",
                                systemImage: verification.isIntegrityVerified ? "checkmark.circle" : "xmark.circle"
                            )
                            Text(verification.verificationSummary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("SHA-256: \(verification.sha256Digest)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                    }
                }

                Toggle("I understand the risks and confirm a backup has been saved.", isOn: $acknowledgedBrickingRisk)
                    .font(.subheadline)
            }
            .padding(24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            DetailFooterBar {
                Spacer()
                Button("Install Verified Firmware", action: onFlashConfirmed)
                    .buttonStyle(.glassProminent)
                    .tint(.red)
                    .focusEffectDisabled()
                    .frame(height: 34)
                    .disabled(
                        !isAuthenticated ||
                        !acknowledgedBrickingRisk ||
                        isDownloadingFirmware ||
                        !(verification?.isModelCompatible ?? false) ||
                        !(verification?.isIntegrityVerified ?? false)
                    )
            }
        }
    }

    @MainActor
    private func openLocalFirmwarePanel() {
        let panel = NSOpenPanel()
        panel.title = "Select AirPort Firmware File"
        panel.message = "Choose a local .basebinary firmware image for \(station.modelDisplayName)."
        panel.prompt = "Select"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        var contentTypes: [UTType] = [.data, .item]
        if let baseBinaryType = UTType(filenameExtension: "basebinary") {
            contentTypes.insert(baseBinaryType, at: 0)
        }
        panel.allowedContentTypes = contentTypes
        panel.begin { response in
            if response == .OK, let url = panel.url {
                onSelectLocalFileURL(url)
            }
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.18), in: Capsule())
    }

    private func actionLabel(for version: String) -> String {
        switch version.compare(station.firmwareVersion, options: .numeric) {
        case .orderedSame: return "Reflash"
        case .orderedDescending: return "Update"
        case .orderedAscending: return "Downgrade"
        }
    }

    private func formattedSize(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "Size unavailable" }
        let mb = Double(bytes) / 1_048_576.0
        return String(format: "%.2f MB", mb)
    }
}
