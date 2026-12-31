import SwiftUI
import AirPortCore

public struct FirmwareMaintenanceView: View {
    public let station: AirPortBaseStation
    public let isAuthenticated: Bool
    public let verification: FirmwareVerificationResult?
    public let onCheckCatalog: () -> Void
    public let onSelectLocalFile: () -> Void
    public let onFlashConfirmed: () -> Void

    @State private var acknowledgedBrickingRisk: Bool = false

    public init(
        station: AirPortBaseStation,
        isAuthenticated: Bool,
        verification: FirmwareVerificationResult?,
        onCheckCatalog: @escaping () -> Void,
        onSelectLocalFile: @escaping () -> Void,
        onFlashConfirmed: @escaping () -> Void
    ) {
        self.station = station
        self.isAuthenticated = isAuthenticated
        self.verification = verification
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
                    HStack(spacing: 12) {
                        Button("Select Local Firmware File...", action: onSelectLocalFile)
                            .buttonStyle(.bordered)
                        Button("Check Official Catalog", action: onCheckCatalog)
                            .buttonStyle(.bordered)
                        Spacer()
                    }
                    .padding(8)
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
}
