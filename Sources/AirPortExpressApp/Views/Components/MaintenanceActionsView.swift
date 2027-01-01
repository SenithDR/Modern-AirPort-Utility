import SwiftUI
import AirPortCore

public struct DetailFooterBar<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) {
            Divider()
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    content
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

public struct MaintenanceActionsView: View {
    public let isAuthenticated: Bool
    public let onExportBackup: (BackupFormat) -> Void
    public let onImportBackup: () -> Void
    public let onRestart: () -> Void
    public let onRestoreDefaults: () -> Void

    @State private var hoveredControl: String?

    public init(
        isAuthenticated: Bool,
        onExportBackup: @escaping (BackupFormat) -> Void,
        onImportBackup: @escaping () -> Void,
        onRestart: @escaping () -> Void,
        onRestoreDefaults: @escaping () -> Void
    ) {
        self.isAuthenticated = isAuthenticated
        self.onExportBackup = onExportBackup
        self.onImportBackup = onImportBackup
        self.onRestart = onRestart
        self.onRestoreDefaults = onRestoreDefaults
    }

    public var body: some View {
        DetailFooterBar {
            Menu {
                Button("Apple Interoperability (.baseconfig)") {
                    onExportBackup(.baseconfig)
                }
                Button("Tarmac Full Fidelity (.apxconfig)") {
                    onExportBackup(.apxconfig)
                }
            } label: {
                HStack(spacing: 5) {
                    Text("Export Backup")
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                }
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background {
                    if hoveredControl == "export" {
                        Capsule().fill(Color.primary.opacity(0.12))
                    }
                }
                .contentShape(Capsule())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .focusEffectDisabled()
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.14)) {
                    hoveredControl = hovering ? "export" : (hoveredControl == "export" ? nil : hoveredControl)
                }
            }
            .glassEffect(.regular.interactive(), in: .capsule)
            .disabled(!isAuthenticated)

            footerButton(title: "Import Backup...", id: "import", action: onImportBackup)

            Spacer()

            footerButton(title: "Restart Base Station", id: "restart", action: onRestart)

            footerButton(title: "Restore Defaults", id: "restore", isDestructive: true, action: onRestoreDefaults)
        }
    }

    @ViewBuilder
    private func footerButton(
        title: String,
        id: String,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .foregroundStyle(isDestructive && isAuthenticated ? Color.red : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background {
                    if hoveredControl == id {
                        Capsule().fill((isDestructive ? Color.red : Color.primary).opacity(0.12))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                hoveredControl = hovering ? id : (hoveredControl == id ? nil : hoveredControl)
            }
        }
        .glassEffect(.regular.interactive(), in: .capsule)
        .disabled(!isAuthenticated)
    }
}
