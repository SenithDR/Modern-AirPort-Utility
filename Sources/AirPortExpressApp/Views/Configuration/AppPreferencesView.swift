import SwiftUI
import AppKit
import UniformTypeIdentifiers
import AirPortCore
import AirPortWebCore

public struct AppPreferencesView: View {
    public var viewModel: AppViewModel?
    @Binding public var backgroundMonitoringEnabled: Bool
    @Binding public var autoConnectSavedDevices: Bool
    @Binding public var glassySidebarEnabled: Bool
    public let onClearSavedCredentials: (() -> Void)?
    public let onClearErrorLogs: (() -> Void)?
    public let onDone: (() -> Void)?

    @State private var portText: String = String(EmbeddedHTTPSServer.defaultPort)
    @State private var newWebUIPassword: String = ""
    @State private var selectedCertMode: TLSCertificateMode = .automaticSelfSigned
    @State private var pendingPEMCertURL: URL?
    @State private var pendingPEMKeyURL: URL?
    @State private var pendingPKCS12URL: URL?
    @State private var pkcs12Passphrase: String = ""
    @State private var showingClearCredentialsConfirm: Bool = false

    public init(
        viewModel: AppViewModel? = nil,
        backgroundMonitoringEnabled: Binding<Bool>,
        autoConnectSavedDevices: Binding<Bool> = .constant(true),
        glassySidebarEnabled: Binding<Bool> = .constant(true),
        onClearSavedCredentials: (() -> Void)? = nil,
        onClearErrorLogs: (() -> Void)? = nil,
        onDone: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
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
                        Text("Configure application behavior, embedded Web UI, TLS certificates, and startup options.")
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

                if let vm = viewModel {
                    embeddedWebUISection(vm: vm)
                    tlsCertificateSection(vm: vm)
                    backgroundModeSection(vm: vm)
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
        .frame(width: 560, height: onDone != nil ? 640 : 580)
        .onAppear {
            if let vm = viewModel {
                portText = String(vm.webUIPort)
                selectedCertMode = vm.tlsProfile.mode
            }
        }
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

    @ViewBuilder
    private func embeddedWebUISection(vm: AppViewModel) -> some View {
        @Bindable var bindableVM = vm

        Section("Embedded Web UI") {
            Toggle("Enable embedded Web UI", isOn: $bindableVM.webUIEnabled)

            HStack(spacing: 10) {
                Circle()
                    .fill(vm.webUIRunningURL != nil ? Color.green : Color.secondary)
                    .frame(width: 8, height: 8)
                if vm.webUIIsStarting {
                    ProgressView().controlSize(.small)
                    Text("Starting server...")
                        .font(.subheadline)
                } else if let url = vm.webUIRunningURL {
                    Text("Running at \(url.absoluteString)")
                        .font(.subheadline)
                        .textSelection(.enabled)
                } else {
                    Text("Stopped")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if vm.webUIRunningURL != nil {
                    Button("Stop") {
                        Task { await vm.stopEmbeddedWebUI() }
                    }
                } else {
                    Button("Start") {
                        applyPortAndStart(vm: vm)
                    }
                    .disabled(vm.webUIIsStarting || !vm.webUIHasPassword)
                }
            }

            if let url = vm.webUIRunningURL {
                HStack(spacing: 10) {
                    Button("Copy URL") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(url.absoluteString, forType: .string)
                    }
                    Button("Open in Browser") {
                        NSWorkspace.shared.open(url)
                    }
                    Spacer()
                }
            }

            HStack {
                Text("Listening Port")
                Spacer()
                TextField("3232", text: $portText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                Button("Apply") {
                    applyPortChange(vm: vm)
                }
            }

            Toggle("Restrict access to this Mac only (127.0.0.1)", isOn: $bindableVM.webUILocalhostOnly)
                .onChange(of: vm.webUILocalhostOnly) { _, _ in
                    Task { await vm.restartEmbeddedWebUIIfRunning() }
                }

            HStack(spacing: 8) {
                SecureField(
                    vm.webUIHasPassword ? "Change Web UI Password" : "Set Web UI Password (required)",
                    text: $newWebUIPassword
                )
                .textFieldStyle(.roundedBorder)
                Button("Save") {
                    vm.saveWebUIPassword(newWebUIPassword)
                    newWebUIPassword = ""
                }
                .disabled(newWebUIPassword.isEmpty)
            }

            if !vm.webUIHasPassword {
                Text("Set an access password before starting the embedded Web UI.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if let errorText = vm.webUIStatusError {
                Text(errorText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    @ViewBuilder
    private func tlsCertificateSection(vm: AppViewModel) -> some View {
        Section("TLS Certificate") {
            Picker("Certificate Source", selection: $selectedCertMode) {
                ForEach(TLSCertificateMode.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }

            if let subject = vm.tlsProfile.subjectSummary {
                HStack {
                    Text("Active Subject")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(subject)
                        .font(.caption.weight(.medium))
                }
            }
            if let expiry = vm.tlsProfile.expiresAt {
                HStack {
                    Text("Expires")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(expiry, style: .date)
                        .font(.caption.weight(.medium))
                }
            }

            switch selectedCertMode {
            case .automaticSelfSigned:
                HStack {
                    Text("Uses a locally generated self-signed HTTPS certificate.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if vm.tlsProfile.mode != .automaticSelfSigned {
                        Button("Use Automatic") {
                            Task { await vm.revertToAutomaticTLSCertificate() }
                        }
                    }
                }

            case .customPEM:
                HStack {
                    Text(pendingPEMCertURL?.lastPathComponent ?? vm.tlsProfile.certificatePath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "No certificate selected")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button("Choose Certificate...") {
                        pendingPEMCertURL = pickFile(title: "Select PEM Certificate", extensions: ["crt", "pem", "cer"])
                    }
                }
                HStack {
                    Text(pendingPEMKeyURL?.lastPathComponent ?? vm.tlsProfile.privateKeyPath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "No private key selected")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button("Choose Private Key...") {
                        pendingPEMKeyURL = pickFile(title: "Select PEM Private Key", extensions: ["key", "pem"])
                    }
                }
                HStack {
                    Button("Revert to Automatic") {
                        selectedCertMode = .automaticSelfSigned
                        Task { await vm.revertToAutomaticTLSCertificate() }
                    }
                    Spacer()
                    Button("Validate & Apply") {
                        guard let cert = pendingPEMCertURL ?? vm.tlsProfile.certificatePath.map(URL.init(fileURLWithPath:)),
                              let key = pendingPEMKeyURL ?? vm.tlsProfile.privateKeyPath.map(URL.init(fileURLWithPath:)) else {
                            vm.tlsStatusError = "Select both a PEM certificate file and a private key file."
                            return
                        }
                        Task { await vm.applyCustomPEMCertificate(certURL: cert, keyURL: key) }
                    }
                }

            case .customPKCS12:
                HStack {
                    Text(pendingPKCS12URL?.lastPathComponent ?? vm.tlsProfile.pkcs12Path.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "No PKCS#12 bundle selected")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button("Choose .p12 / .pfx...") {
                        pendingPKCS12URL = pickFile(title: "Select PKCS#12 Bundle", extensions: ["p12", "pfx"])
                    }
                }
                SecureField("Import Passphrase (optional)", text: $pkcs12Passphrase)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button("Revert to Automatic") {
                        selectedCertMode = .automaticSelfSigned
                        Task { await vm.revertToAutomaticTLSCertificate() }
                    }
                    Spacer()
                    Button("Validate & Apply") {
                        guard let bundle = pendingPKCS12URL ?? vm.tlsProfile.pkcs12Path.map(URL.init(fileURLWithPath:)) else {
                            vm.tlsStatusError = "Select a PKCS#12 (.p12 or .pfx) certificate bundle."
                            return
                        }
                        Task { await vm.applyCustomPKCS12Certificate(bundleURL: bundle, passphrase: pkcs12Passphrase) }
                    }
                }
            }

            if let tlsError = vm.tlsStatusError {
                Text(tlsError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    @ViewBuilder
    private func backgroundModeSection(vm: AppViewModel) -> some View {
        @Bindable var bindableVM = vm

        Section("Background Mode and Startup") {
            if !vm.webUIEnabled {
                Text("Enable the embedded Web UI to keep Tarmac running in the background or start automatically at login.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Toggle("Keep running in background when window closes", isOn: $bindableVM.backgroundSettings.keepRunningInBackground)
                .disabled(!vm.webUIEnabled)

            Toggle(
                "Start automatically at login",
                isOn: Binding(
                    get: { vm.backgroundSettings.launchAtLogin },
                    set: { vm.setLaunchAtLogin($0) }
                )
            )
            .disabled(!vm.webUIEnabled)

            Picker("On login launch", selection: $bindableVM.backgroundSettings.startupVisibility) {
                ForEach(StartupWindowVisibility.allCases, id: \.self) { choice in
                    Text(choice.displayName).tag(choice)
                }
            }
            .disabled(!vm.webUIEnabled || !vm.backgroundSettings.launchAtLogin)

            Toggle("Show menu bar icon when running in background", isOn: $bindableVM.backgroundSettings.showMenuBarIconInBackground)
                .disabled(!vm.webUIEnabled || !vm.backgroundSettings.keepRunningInBackground)

            Text("The Dock icon hides automatically while Tarmac runs in the background with no open windows. Reopen Tarmac from Spotlight, Applications, or Finder to show the running instance.")
                .font(.caption2)
                .foregroundStyle(.secondary)

            if let msg = vm.loginItemStatusMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func applyPortChange(vm: AppViewModel) {
        guard let parsed = UInt16(portText.trimmingCharacters(in: .whitespaces)),
              parsed >= 1024 && parsed <= 65535 else {
            vm.webUIStatusError = "Choose a valid port number between 1024 and 65535."
            return
        }
        vm.webUIStatusError = nil
        vm.webUIPort = parsed
        Task { await vm.restartEmbeddedWebUIIfRunning() }
    }

    private func applyPortAndStart(vm: AppViewModel) {
        guard let parsed = UInt16(portText.trimmingCharacters(in: .whitespaces)),
              parsed >= 1024 && parsed <= 65535 else {
            vm.webUIStatusError = "Choose a valid port number between 1024 and 65535."
            return
        }
        vm.webUIPort = parsed
        Task { await vm.startEmbeddedWebUI() }
    }

    @MainActor
    private func pickFile(title: String, extensions: [String]) -> URL? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        let types = extensions.compactMap { UTType(filenameExtension: $0) }
        panel.allowedContentTypes = types.isEmpty ? [.data] : types
        return panel.runModal() == .OK ? panel.url : nil
    }

    private var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.2"
    }

    private var appBuild: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "3"
    }

    private func revealLogFolder() {
        let logDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/AirPortExpress")
        try? FileManager.default.createDirectory(at: logDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(logDir)
    }
}
