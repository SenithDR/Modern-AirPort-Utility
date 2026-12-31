import SwiftUI
import AirPortCore

public struct MaintenanceActionsView: View {
    public let isAuthenticated: Bool
    public let onExportBackup: (BackupFormat) -> Void
    public let onImportBackup: () -> Void
    public let onRestart: () -> Void
    public let onRestoreDefaults: () -> Void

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
        GroupBox("Maintenance and Backups") {
            HStack(spacing: 10) {
                Menu("Export Backup") {
                    Button("Apple Interoperability (.baseconfig)") {
                        onExportBackup(.baseconfig)
                    }
                    Button("AirPortExpress Full Fidelity (.apxconfig)") {
                        onExportBackup(.apxconfig)
                    }
                }
                .disabled(!isAuthenticated)

                Button("Import Backup...", action: onImportBackup)
                    .disabled(!isAuthenticated)

                Spacer()

                Button("Restart Base Station", action: onRestart)
                    .disabled(!isAuthenticated)

                Button("Restore Defaults...", role: .destructive, action: onRestoreDefaults)
                    .disabled(!isAuthenticated)
            }
            .padding(6)
        }
    }
}
