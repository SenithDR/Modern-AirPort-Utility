import SwiftUI
import AirPortCore

@main
struct AirPortExpressApp: App {
    @NSApplicationDelegateAdaptor(BackgroundRuntimeController.self) private var backgroundController
    @State private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("Tarmac", id: "main") {
            MainContentView(viewModel: viewModel)
                .frame(minWidth: 920, minHeight: 620)
                .containerBackground(.thinMaterial, for: .window)
                .task {
                    backgroundController.viewModel = viewModel
                    backgroundController.syncRuntimeState()
                    backgroundController.applyInitialLaunchVisibilityIfNeeded()
                    viewModel.startDiscovery()
                }
        }
        .commands {
            CommandMenu("Base Station") {
                Button("Configure Other...") {
                    viewModel.showingConfigureOther = true
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("Network Layout") {
                    openNetworkLayoutWindow()
                }
                .keyboardShortcut("l", modifiers: [.command])

                Button("Refresh Devices") {
                    viewModel.refreshDiscovery()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }

        Window("Network Layout", id: "network-layout") {
            let authedIDs = Set(viewModel.devices.filter { viewModel.isAuthenticated(for: $0) }.map(\.id))
            NetworkLayoutView(
                devices: viewModel.devices,
                authenticatedDeviceIDs: authedIDs,
                onSelectInMainWindow: { station in
                    viewModel.selectedDeviceID = station.id
                    backgroundController.showMainWindow()
                },
                onRefresh: { viewModel.refreshDiscovery() },
                onConfigureOther: {
                    backgroundController.showMainWindow()
                    viewModel.showingConfigureOther = true
                }
            )
            .frame(minWidth: 680, minHeight: 460)
        }

        Settings {
            AppPreferencesView(
                viewModel: viewModel,
                backgroundMonitoringEnabled: $viewModel.backgroundMonitoringEnabled,
                autoConnectSavedDevices: $viewModel.autoConnectSavedDevices,
                glassySidebarEnabled: $viewModel.glassySidebarEnabled,
                onClearSavedCredentials: { viewModel.clearAllSavedCredentials() },
                onClearErrorLogs: { Task { await viewModel.clearErrorLogs() } }
            )
        }
    }

    @MainActor
    private func openNetworkLayoutWindow() {
        NotificationCenter.default.post(name: .openNetworkLayoutWindow, object: nil)
    }
}

private extension Notification.Name {
    static let openNetworkLayoutWindow = Notification.Name("com.tarmac.utility.openNetworkLayout")
}

struct MainContentView: View {
    @Environment(\.openWindow) private var openWindow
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
            Group {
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
            .background(Color(nsColor: .windowBackgroundColor))
            .overlay(alignment: .top) {
                notificationOverlay
            }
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
        .onReceive(NotificationCenter.default.publisher(for: .openNetworkLayoutWindow)) { _ in
            openWindow(id: "network-layout")
        }
        .onAppear {
            BackgroundRuntimeController.shared?.openMainWindowAction = {
                openWindow(id: "main")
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
                viewModel: viewModel,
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
    private var notificationOverlay: some View {
        VStack(spacing: 8) {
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
                .padding(.vertical, 11)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.regularMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.accentColor.opacity(0.14))
                        )
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.accentColor.opacity(0.45), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let error = viewModel.activeError {
                ErrorBannerView(error: error) {
                    viewModel.activeError = nil
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let status = viewModel.statusMessage, !status.isEmpty {
                let isSuccess = isSuccessStatus(status)
                let accent: Color = isSuccess ? .green : .accentColor
                HStack(spacing: 10) {
                    Image(systemName: isSuccess ? "checkmark.circle.fill" : "info.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(status)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button {
                        viewModel.statusMessage = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .accessibilityLabel("Dismiss status message")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.regularMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(accent.opacity(0.18))
                        )
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(accent.opacity(0.60), lineWidth: 1.2)
                )
                .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .animation(.easeInOut(duration: 0.2), value: viewModel.statusMessage)
        .animation(.easeInOut(duration: 0.2), value: viewModel.activeError?.code)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isLoading)
    }

    @ViewBuilder
    private func detailWorkspace(for station: AirPortBaseStation) -> some View {
        DeviceDetailContainerView(viewModel: viewModel, station: station)
    }

    private func isSuccessStatus(_ message: String) -> Bool {
        let lower = message.lowercased()
        let keywords = ["connected", "updated", "saved", "verified", "exported", "imported", "sent", "cleared", "removed"]
        return keywords.contains(where: { lower.contains($0) })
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
