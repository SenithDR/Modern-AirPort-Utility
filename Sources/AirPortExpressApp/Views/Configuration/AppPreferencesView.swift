import SwiftUI
import AppKit

public struct AppPreferencesView: View {
    @Binding public var backgroundMonitoringEnabled: Bool
    @Binding public var autoConnectSavedDevices: Bool
    @Binding public var glassySidebarEnabled: Bool
    public let onClearSavedCredentials: (() -> Void)?
    public let onClearErrorLogs: (() -> Void)?
    public let onDone: (() -> Void)?

    @State private var webUIEnabled: Bool = false
    @State private var webUIPassword: String = ""
    @State private var allowHTTP: Bool = false
    @State private var showingClearCredentialsConfirm: Bool = false

    public init(
        backgroundMonitoringEnabled: Binding<Bool>,
        autoConnectSavedDevices: Binding<Bool> = .constant(true),
        glassySidebarEnabled: Binding<Bool> = .constant(true),
        onClearSavedCredentials: (() -> Void)? = nil,
        onClearErrorLogs: (() -> Void)? = nil,
        onDone: (() -> Void)? = nil
    ) {
        self._backgroundMonitoringEnabled = backgroundMonitoringEnabled
        self._autoConnectSavedDevices = autoConnectSavedDevices
        self._glassySidebarEnabled = glassySidebarEnabled
        self.onClearSavedCredentials = onClearSavedCredentials
        self.onClearErrorLogs = onClearErrorLogs
        self.onDone = onDone
    }

    public var body: some View {
        VStack(spacing: 0) {
            if onDone != nil {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tarmac Settings")
                            .font(.title3.weight(.semibold))
                        Text("Configure application behavior, appearance, and diagnostics.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 6)
            }

            Form {
                Section("General") {
                    Toggle("Automatically sign in with saved Keychain passwords", isOn: $autoConnectSavedDevices)
                    Toggle("Monitor AirPort base stations for status warnings and outages", isOn: $backgroundMonitoringEnabled)
                }

                Section("Appearance") {
                    Toggle("Enhanced Liquid Glass sidebar", isOn: $glassySidebarEnabled)
                    Text("Uses translucent materials and frosted cards for the base station sidebar.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Credentials and Diagnostics") {
                    HStack {
                        Text("Saved base station passwords")
                        Spacer()
                        Button("Clear Saved Passwords", role: .destructive) {
                            showingClearCredentialsConfirm = true
                        }
                        .disabled(onClearSavedCredentials == nil)
                    }

                    HStack {
                        Text("Error-only redacted logs (14-day, 10 MB limit)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Reveal in Finder") {
                            revealLogFolder()
                        }
                        Button("Clear Logs") {
                            onClearErrorLogs?()
                        }
                        .disabled(onClearErrorLogs == nil)
                    }
                }

                Section("Password-Protected Web UI (CLI)") {
                    Toggle("Enable local network Web UI console", isOn: $webUIEnabled)
                    if webUIEnabled {
                        SecureField("Web UI Access Password", text: $webUIPassword)
                        Toggle("Allow plain HTTP (reverse proxy or localhost only)", isOn: $allowHTTP)
                        Text("Start from Terminal with: AIRPORT_WEB_PASSWORD=\"...\" swift run AirPortWebServer")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
                Section("About Tarmac") {
                    HStack {
                        Text("Tarmac")
                            .fontWeight(.semibold)
                        Spacer()
                        Text("Version \(appVersion) (Build \(appBuild))")
                            .foregroundStyle(.secondary)
                    }
                    Text("Open-source, clean-room replacement for Apple AirPort Utility built with native macOS frameworks.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 16) {
                        Link("GitHub Repository", destination: URL(string: "https://github.com/SenithDR/Modern-AirPort-Utility")!)
                        Link("Releases", destination: URL(string: "https://github.com/SenithDR/Modern-AirPort-Utility/releases")!)
                        Spacer()
                    }
                    .font(.caption)
                }
            }
            .formStyle(.grouped)

            if let onDone {
                HStack {
                    Spacer()
                    Button("Done", action: onDone)
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.glassProminent)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
        .frame(width: 520, height: onDone != nil ? 540 : 480)
        .confirmationDialog(
            "Clear all saved base station passwords?",
            isPresented: $showingClearCredentialsConfirm,
            titleVisibility: .visible
        ) {
            Button("Clear Passwords", role: .destructive) {
                onClearSavedCredentials?()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You will need to enter the password the next time you connect to each base station.")
        }
    }

    private var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.1"
    }

    private var appBuild: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "2"
    }

    private func revealLogFolder() {
        let logDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/AirPortExpress")
        try? FileManager.default.createDirectory(at: logDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(logDir)
    }
}
