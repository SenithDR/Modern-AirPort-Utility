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
                        TextField("Time Zone", text: $config.timeZoneIdentifier)
                            .textFieldStyle(.roundedBorder)
                        TextField("NTP Time Server", text: $config.ntpServer)
                            .textFieldStyle(.roundedBorder)
                        Toggle("Save diagnostics and usage information", isOn: $config.saveDiagnosticsAndUsage)
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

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
}
