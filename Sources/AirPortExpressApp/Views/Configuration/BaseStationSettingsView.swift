import SwiftUI
import AirPortCore

public struct BaseStationSettingsView: View {
    @Binding public var config: BaseStationConfiguration
    public let isAuthenticated: Bool
    public let onReviewChanges: () -> Void
    @State private var verifyPassword: String = ""
    @State private var newPasswordText: String = ""
    @State private var validationError: String?

    public init(config: Binding<BaseStationConfiguration>, isAuthenticated: Bool, onReviewChanges: @escaping () -> Void) {
        self._config = config
        self.isAuthenticated = isAuthenticated
        self.onReviewChanges = onReviewChanges
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Base Station")
                        .font(.title2.weight(.semibold))
                    Text("Set the device name, administrator password, and system preferences.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                GroupBox("Identity and Access") {
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("Base Station Name", text: $config.name)
                            .textFieldStyle(.roundedBorder)
                        SecureField("New Base Station Password (optional)", text: $newPasswordText)
                            .textFieldStyle(.roundedBorder)
                        SecureField("Verify New Password", text: $verifyPassword)
                            .textFieldStyle(.roundedBorder)
                        Toggle("Allow setup over WAN", isOn: $config.allowSetupOverWAN)
                        Toggle("Remember password in Keychain for this device", isOn: $config.rememberPasswordInOSStore)
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                GroupBox("Time and Diagnostics") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Time Zone", selection: $config.timeZoneIdentifier) {
                            ForEach(availableTimeZones, id: \.self) { identifier in
                                Text(formattedTimeZoneLabel(for: identifier))
                                    .tag(identifier)
                            }
                        }
                        TextField("NTP Time Server", text: $config.ntpServer)
                            .textFieldStyle(.roundedBorder)
                        Toggle("Save diagnostics and usage information", isOn: $config.saveDiagnosticsAndUsage)
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)
                .onAppear {
                    if config.timeZoneIdentifier.isEmpty {
                        config.timeZoneIdentifier = TimeZone.current.identifier
                    }
                }

                if let validationError {
                    Text(validationError).font(.caption).foregroundStyle(.red)
                }

                GlassEffectContainer(spacing: 12) {
                    HStack {
                        Spacer()
                        Button("Review Changes") {
                            validationError = nil
                            if !newPasswordText.isEmpty && newPasswordText != verifyPassword {
                                validationError = "The base station passwords do not match."
                                return
                            }
                            config.newPassword = newPasswordText.isEmpty ? nil : SecretValue(newPasswordText)
                            onReviewChanges()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!isAuthenticated)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
            }
            .padding(24)
        }
    }

    private var availableTimeZones: [String] {
        var ids = TimeZone.knownTimeZoneIdentifiers
        let current = config.timeZoneIdentifier.isEmpty ? TimeZone.current.identifier : config.timeZoneIdentifier
        if !ids.contains(current) {
            ids.append(current)
        }
        return ids.sorted()
    }

    private func formattedTimeZoneLabel(for identifier: String) -> String {
        guard let tz = TimeZone(identifier: identifier) else { return identifier }
        let seconds = tz.secondsFromGMT()
        let sign = seconds >= 0 ? "+" : "-"
        let absSeconds = abs(seconds)
        let hours = absSeconds / 3600
        let minutes = (absSeconds % 3600) / 60
        let offset = minutes == 0
            ? String(format: "GMT%@%d", sign, hours)
            : String(format: "GMT%@%d:%02d", sign, hours, minutes)
        let readable = identifier.replacingOccurrences(of: "_", with: " ")
        return "\(readable) (\(offset))"
    }
}
