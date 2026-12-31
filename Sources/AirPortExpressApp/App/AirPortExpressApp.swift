import SwiftUI
import AirPortCore

@main
struct AirPortExpressApp: App {
    @State private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("AirPortExpress") {
            MainContentView(viewModel: viewModel)
                .frame(minWidth: 920, minHeight: 620)
                .task {
                    viewModel.startDiscovery()
                }
        }
        .commands {
            CommandMenu("Base Station") {
                Button("Configure Other...") {
                    viewModel.showingConfigureOther = true
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("Refresh Devices") {
                    viewModel.refreshDiscovery()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }
    }
}

struct MainContentView: View {
    @Bindable var viewModel: AppViewModel

    var body: some View {
        NavigationSplitView {
            TopologyView(
                devices: viewModel.devices,
                selectedDeviceID: $viewModel.selectedDeviceID,
                onConfigureOther: { viewModel.showingConfigureOther = true },
                onRefresh: { viewModel.refreshDiscovery() }
            )
            .navigationSplitViewColumnWidth(min: 230, ideal: 260, max: 320)
        } detail: {
            VStack(spacing: 0) {
                if let error = viewModel.activeError {
                    ErrorBannerView(error: error) {
                        viewModel.activeError = nil
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                }

                if let station = viewModel.selectedDevice {
                    detailWorkspace(for: station)
                } else {
                    ContentUnavailableView(
                        "Select an AirPort Base Station",
                        systemImage: "airplayaudio",
                        description: Text("Choose a discovered device from the sidebar, or select Configure Other to connect by IP address.")
                    )
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .automatic) {
                    GlassEffectContainer(spacing: 8) {
                        Picker("Section", selection: $viewModel.selectedTab) {
                            ForEach(visibleTabs(for: viewModel.selectedDevice)) { tab in
                                Label(tab.rawValue, systemImage: tab.systemImage)
                                    .tag(tab)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
            }
        }
        .sheet(isPresented: $viewModel.showingConfigureOther) {
            ConfigureOtherSheet(
                initialHost: viewModel.selectedDevice?.ipAddress ?? "",
                isLoading: viewModel.isLoading,
                onConnect: { host, password, remember in
                    Task {
                        await viewModel.connectDirect(host: host, password: password, rememberInKeychain: remember)
                    }
                },
                onCancel: {
                    viewModel.showingConfigureOther = false
                }
            )
        }
        .sheet(item: Binding(
            get: { viewModel.pendingChangeSet.map { IdentifiableChangeSet(changeSet: $0) } },
            set: { if $0 == nil { viewModel.cancelPendingChanges() } }
        )) { wrapper in
            ConfirmationSheet(
                changeSet: wrapper.changeSet,
                onConfirm: {
                    Task { await viewModel.confirmPendingChanges() }
                },
                onCancel: {
                    viewModel.cancelPendingChanges()
                }
            )
        }
    }

    @ViewBuilder
    private func detailWorkspace(for station: AirPortBaseStation) -> some View {
        switch viewModel.selectedTab {
        case .summary:
            DeviceSummaryView(
                station: station,
                isAuthenticated: viewModel.activeSession?.deviceId == station.id,
                clients: viewModel.connectedClients,
                onConnectTapped: { viewModel.showingConfigureOther = true }
            )
        case .airPlay:
            AirPlaySettingsView(
                currentConfig: viewModel.airPlayConfig,
                isAuthenticated: viewModel.activeSession?.deviceId == station.id,
                onReviewChanges: { draft in
                    Task { await viewModel.stageAirPlayUpdate(draft) }
                },
                onAuthenticateTapped: { viewModel.showingConfigureOther = true }
            )
        default:
            ContentUnavailableView(
                viewModel.selectedTab.rawValue,
                systemImage: viewModel.selectedTab.systemImage,
                description: Text("This section is scheduled for the next implementation phase.")
            )
        }
    }

    private func visibleTabs(for station: AirPortBaseStation?) -> [DetailTab] {
        guard let station else { return [.summary, .airPlay] }
        var tabs: [DetailTab] = [.summary]
        if station.capabilities.supportsAirPlay {
            tabs.append(.airPlay)
        }
        tabs.append(contentsOf: [.baseStation, .internet, .wireless, .network, .auxiliary, .advanced, .firmware])
        return tabs
    }
}

private struct IdentifiableChangeSet: Identifiable {
    let changeSet: PendingChangeSet
    var id: String { changeSet.confirmationToken }
}
