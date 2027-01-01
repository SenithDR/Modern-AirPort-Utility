import SwiftUI
import AirPortCore

@main
struct AirPortExpressApp: App {
    @State private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("Tarmac") {
            MainContentView(viewModel: viewModel)
                .frame(minWidth: 920, minHeight: 620)
                .containerBackground(.thinMaterial, for: .window)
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
        Settings {
            AppPreferencesView(
                backgroundMonitoringEnabled: $viewModel.backgroundMonitoringEnabled,
                autoConnectSavedDevices: $viewModel.autoConnectSavedDevices,
                glassySidebarEnabled: $viewModel.glassySidebarEnabled,
                onClearSavedCredentials: { viewModel.clearAllSavedCredentials() },
                onClearErrorLogs: { Task { await viewModel.clearErrorLogs() } }
            )
        }
    }
}

struct MainContentView: View {
    @Bindable var viewModel: AppViewModel
    @State private var hoveredTab: DetailTab?

    var body: some View {
        let authedIDs = Set(viewModel.devices.filter { viewModel.isAuthenticated(for: $0) }.map(\.id))

        NavigationSplitView {
            TopologyView(
                devices: viewModel.devices,
                selectedDeviceID: $viewModel.selectedDeviceID,
                authenticatedDeviceIDs: authedIDs,
                glassyStyle: viewModel.glassySidebarEnabled,
                onConfigureOther: { viewModel.showingConfigureOther = true },
                onRefresh: { viewModel.refreshDiscovery() },
                onOpenSettings: { viewModel.showingAppSettings = true }
            )
            .navigationSplitViewColumnWidth(min: 260, ideal: 280, max: 340)
        } detail: {
            VStack(spacing: 0) {
                if viewModel.isLoading {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text(viewModel.loadingMessage ?? "Working...")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                }

                if let error = viewModel.activeError {
                    ErrorBannerView(error: error) {
                        viewModel.activeError = nil
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                }

                if let status = viewModel.statusMessage, !status.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                        Text(status)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Button {
                            viewModel.statusMessage = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                        .accessibilityLabel("Dismiss status message")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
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
            .animation(.easeInOut(duration: 0.2), value: viewModel.statusMessage)
            .background(Color(nsColor: .windowBackgroundColor))
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    HStack(spacing: 2) {
                        ForEach(visibleTabs(for: viewModel.selectedDevice)) { tab in
                            let isSelected = viewModel.selectedTab == tab
                            let isHovered = hoveredTab == tab
                            Button {
                                viewModel.selectedTab = tab
                            } label: {
                                Image(systemName: tab.systemImage)
                                    .font(.system(size: 15, weight: .medium))
                                    .frame(width: 34, height: 30)
                                    .foregroundStyle((isSelected || isHovered) ? Color.primary : Color.secondary)
                                    .background {
                                        if isSelected {
                                            Capsule()
                                                .fill(Color.primary.opacity(0.20))
                                        } else if isHovered {
                                            Capsule()
                                                .fill(Color.primary.opacity(0.10))
                                        }
                                    }
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .focusEffectDisabled()
                            .onHover { hovering in
                                withAnimation(.easeInOut(duration: 0.14)) {
                                    hoveredTab = hovering ? tab : (hoveredTab == tab ? nil : hoveredTab)
                                }
                            }
                            .help(tab.rawValue)
                            .accessibilityLabel(tab.rawValue)
                        }
                    }
                    .padding(3)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.trailing, 6)
                    .disabled(viewModel.selectedDevice == nil)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .onChange(of: viewModel.selectedDeviceID) { _, newID in
            guard let newID, let station = viewModel.devices.first(where: { $0.id == newID }) else { return }
            Task {
                await viewModel.autoAuthenticateIfPossible(for: station)
            }
        }
        .sheet(isPresented: $viewModel.showingConfigureOther) {
            let selected = viewModel.selectedDevice
            let saved = viewModel.savedPassword(for: selected)?.unsafeRawValue ?? ""
            ConfigureOtherSheet(
                initialHost: viewModel.preferredHost(for: selected),
                initialPassword: saved,
                initialRememberInKeychain: true,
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
        .sheet(isPresented: $viewModel.showingAppSettings) {
            AppPreferencesView(
                backgroundMonitoringEnabled: $viewModel.backgroundMonitoringEnabled,
                autoConnectSavedDevices: $viewModel.autoConnectSavedDevices,
                glassySidebarEnabled: $viewModel.glassySidebarEnabled,
                onClearSavedCredentials: { viewModel.clearAllSavedCredentials() },
                onClearErrorLogs: { Task { await viewModel.clearErrorLogs() } },
                onDone: { viewModel.showingAppSettings = false }
            )
        }
        .sheet(item: Binding(
            get: { viewModel.pendingChangeSet.map { IdentifiableChangeSet(changeSet: $0) } },
            set: { if $0 == nil { viewModel.cancelPendingChanges() } }
        )) { wrapper in
            ConfirmationSheet(
                changeSet: wrapper.changeSet,
                isLoading: viewModel.isLoading,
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
        DeviceDetailContainerView(viewModel: viewModel, station: station)
    }

    private func visibleTabs(for station: AirPortBaseStation?) -> [DetailTab] {
        guard let station else { return DetailTab.allCases }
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
