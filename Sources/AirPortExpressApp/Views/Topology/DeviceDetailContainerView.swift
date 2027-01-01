import SwiftUI
import AirPortCore

public struct DeviceDetailContainerView: View {
    @Bindable var viewModel: AppViewModel
    public let station: AirPortBaseStation

    public init(viewModel: AppViewModel, station: AirPortBaseStation) {
        self.viewModel = viewModel
        self.station = station
    }

    public var body: some View {
        let isAuthed = viewModel.isAuthenticated(for: station)

        VStack(spacing: 0) {
            switch viewModel.selectedTab {
            case .summary:
                VStack(spacing: 0) {
                    DeviceSummaryView(
                        station: station,
                        isAuthenticated: isAuthed,
                        clients: viewModel.connectedClients,
                        onConnectTapped: { viewModel.showingConfigureOther = true }
                    )
                    MaintenanceActionsView(
                        isAuthenticated: isAuthed,
                        onExportBackup: { format in
                            Task { await viewModel.exportBackup(format: format, for: station) }
                        },
                        onImportBackup: {
                            viewModel.statusMessage = "Select a .baseconfig or .apxconfig file to preview selective restore."
                        },
                        onRestart: {
                            Task { await viewModel.stageMaintenanceAction(.restart, for: station) }
                        },
                        onRestoreDefaults: {
                            Task { await viewModel.stageMaintenanceAction(.restoreDefaults, for: station) }
                        }
                    )
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                }
            case .airPlay:
                AirPlaySettingsView(
                    currentConfig: viewModel.airPlayConfig,
                    isAuthenticated: isAuthed,
                    onReviewChanges: { draft in
                        Task { await viewModel.stageAirPlayUpdate(draft) }
                    },
                    onAuthenticateTapped: { viewModel.showingConfigureOther = true }
                )
                .id("\(station.id)-\(isAuthed)")
            case .baseStation:
                BaseStationSettingsView(
                    config: $viewModel.coreConfig.baseStation,
                    isAuthenticated: isAuthed,
                    onReviewChanges: {
                        Task { await viewModel.stageCoreConfigUpdate() }
                    }
                )
            case .internet:
                InternetSettingsView(
                    config: $viewModel.coreConfig.internet,
                    isAuthenticated: isAuthed,
                    onReviewChanges: {
                        Task { await viewModel.stageCoreConfigUpdate() }
                    }
                )
            case .wireless:
                WirelessSettingsView(
                    config: $viewModel.coreConfig.wireless,
                    isAuthenticated: isAuthed,
                    onReviewChanges: {
                        Task { await viewModel.stageCoreConfigUpdate() }
                    }
                )
            case .network:
                NetworkSettingsView(
                    config: $viewModel.coreConfig.network,
                    isAuthenticated: isAuthed,
                    onReviewChanges: {
                        Task { await viewModel.stageCoreConfigUpdate() }
                    }
                )
            case .auxiliary:
                AuxiliaryHardwareView(
                    station: station,
                    config: $viewModel.auxiliaryConfig,
                    isAuthenticated: isAuthed
                )
            case .advanced:
                AdvancedOptionsView(
                    config: $viewModel.advancedConfig,
                    diagnostics: viewModel.airPlayDiagnostics,
                    deviceLogs: viewModel.deviceLogs,
                    isAuthenticated: isAuthed,
                    onReviewChanges: {
                        Task { await viewModel.stageAdvancedConfigUpdate() }
                    },
                    onRefreshDiagnostics: {
                        Task { await viewModel.loadDiagnostics(for: station) }
                    },
                    onRefreshDeviceLogs: {
                        Task { await viewModel.loadDeviceLogs() }
                    },
                    onStageRawEdit: { key, value in
                        Task { await viewModel.stageRawEdit(key: key, value: value) }
                    }
                )
            case .firmware:
                FirmwareMaintenanceView(
                    station: station,
                    isAuthenticated: isAuthed,
                    verification: viewModel.firmwareVerification,
                    catalogPackages: viewModel.firmwareCatalog,
                    selectedPackage: viewModel.selectedFirmwarePackage,
                    isLoadingCatalog: viewModel.isLoadingCatalog,
                    isDownloadingFirmware: viewModel.isDownloadingFirmware,
                    catalogStatusMessage: viewModel.catalogStatusMessage,
                    onCheckCatalog: {
                        Task { await viewModel.checkFirmwareCatalog(for: station) }
                    },
                    onSelectCatalogPackage: { pkg in
                        Task { await viewModel.selectCatalogFirmware(pkg, for: station) }
                    },
                    onSelectLocalFileURL: { url in
                        Task { await viewModel.selectLocalFirmwareFile(url: url, for: station) }
                    },
                    onFlashConfirmed: {
                        Task { await viewModel.stageFirmwareFlash(for: station) }
                    }
                )
            }
        }
    }
}
