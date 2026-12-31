import SwiftUI
import AirPortCore

public struct FirmwareMaintenanceView: View {
    public let station: AirPortBaseStation
    public let isAuthenticated: Bool
    public let verification: FirmwareVerificationResult?
    public let catalogPackages: [FirmwarePackage]
    public let isLoadingCatalog: Bool
    public let catalogStatusMessage: String?
    public let onCheckCatalog: () -> Void
    public let onSelectLocalFile: () -> Void
    public let onFlashConfirmed: () -> Void

    @State private var acknowledgedBrickingRisk: Bool = false

    public init(
        station: AirPortBaseStation,
        isAuthenticated: Bool,
        verification: FirmwareVerificationResult?,
        catalogPackages: [FirmwarePackage] = [],
        isLoadingCatalog: Bool = false,
        catalogStatusMessage: String? = nil,
        onCheckCatalog: @escaping () -> Void,
        onSelectLocalFile: @escaping () -> Void,
        onFlashConfirmed: @escaping () -> Void
    ) {
        self.station = station
        self.isAuthenticated = isAuthenticated
        self.verification = verification
        self.catalogPackages = catalogPackages
        self.isLoadingCatalog = isLoadingCatalog
        self.catalogStatusMessage = catalogStatusMessage
        self.onCheckCatalog = onCheckCatalog
        self.onSelectLocalFile = onSelectLocalFile
        self.onFlashConfirmed = onFlashConfirmed
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Firmware Maintenance")
                        .font(.title2.weight(.semibold))
                    Text("Isolated area for firmware updates and rollbacks. Current version: \(station.firmwareVersion).")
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
                            Button("Select Local Firmware File...", action: onSelectLocalFile)
                                .buttonStyle(.bordered)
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
                            .disabled(isLoadingCatalog)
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
                            ForEach(catalogPackages) { pkg in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 8) {
                                            Text("Version \(pkg.version)")
                                                .font(.subheadline.weight(.medium))
                                            if pkg.isNewest {
                                                Text("Newest")
                                                    .font(.caption2.weight(.semibold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(.green.opacity(0.18), in: Capsule())
                                            }
                                            if pkg.version == station.firmwareVersion {
                                                Text("Installed")
                                                    .font(.caption2.weight(.semibold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(.blue.opacity(0.18), in: Capsule())
                                            }
                                        }
                                        Text(formattedSize(pkg.sizeBytes))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                                if pkg.id != catalogPackages.last?.id {
                                    Divider()
                                }
                            }
                        }
                        .padding(8)
                    }
                }

                if let verification {
                    GroupBox("Verification Result") {
                        VStack(alignment: .leading, spacing: 6) {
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

                GlassEffectContainer(spacing: 12) {
                    HStack {
                        Spacer()
                        Button("Install Verified Firmware", action: onFlashConfirmed)
                            .buttonStyle(.borderedProminent)
                            .tint(.red)
                            .disabled(
                                !isAuthenticated ||
                                !acknowledgedBrickingRisk ||
                                !(verification?.isModelCompatible ?? false) ||
                                !(verification?.isIntegrityVerified ?? false)
                            )
                            .glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
            }
            .padding(24)
        }
    }

    private func formattedSize(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "Size unavailable" }
        let mb = Double(bytes) / 1_048_576.0
        return String(format: "%.2f MB", mb)
    }
}
