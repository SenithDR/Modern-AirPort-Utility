import SwiftUI
import AirPortCore

public struct ConfirmationSheet: View {
    public let changeSet: PendingChangeSet
    public let isLoading: Bool
    public let onConfirm: () -> Void
    public let onCancel: () -> Void

    public init(changeSet: PendingChangeSet, isLoading: Bool = false, onConfirm: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.changeSet = changeSet
        self.isLoading = isLoading
        self.onConfirm = onConfirm
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "checkmark.shield")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Review Pending Changes")
                        .font(.title3.weight(.semibold))
                    Text("No settings will be written to your base station until you confirm.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if !changeSet.warnings.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(changeSet.warnings) { warning in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: warning.level == .critical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(warning.level == .critical ? .red : .orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(warning.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(warning.message)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if !changeSet.diffs.isEmpty {
                List(changeSet.diffs) { diff in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(diff.fieldLabel)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(diff.section)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(.quaternary.opacity(0.6), in: Capsule())
                        }
                        HStack(spacing: 8) {
                            Text(diff.oldDisplayValue)
                                .foregroundStyle(.secondary)
                            Image(systemName: "arrow.right")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(diff.newDisplayValue)
                                .fontWeight(.medium)
                        }
                        .font(.caption)
                    }
                    .padding(.vertical, 3)
                }
                .listStyle(.inset)
                .frame(minHeight: 160, maxHeight: 280)
            }

            GlassEffectContainer(spacing: 12) {
                HStack {
                    Spacer()
                    Button("Cancel", action: onCancel)
                        .keyboardShortcut(.cancelAction)
                    Button("Confirm and Apply", action: onConfirm)
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.glassProminent)
                        .disabled(isLoading)
                }
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}
