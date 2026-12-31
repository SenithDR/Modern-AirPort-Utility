import SwiftUI
import AirPortCore

public struct WirelessSettingsView: View {
    @Binding public var config: WirelessConfiguration
    public let isAuthenticated: Bool
    public let onReviewChanges: () -> Void
    @State private var passphraseText: String = ""

    public init(config: Binding<WirelessConfiguration>, isAuthenticated: Bool, onReviewChanges: @escaping () -> Void) {
        self._config = config
        self.isAuthenticated = isAuthenticated
        self.onReviewChanges = onReviewChanges
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Wireless")
                        .font(.title2.weight(.semibold))
                    Text("Choose Off for wired Ethernet AirPlay 2 setups, or Join to connect over Wi-Fi.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                GroupBox("Wireless Mode") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Network Mode", selection: $config.networkMode) {
                            ForEach(WirelessNetworkMode.allCases, id: \.self) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }

                        if config.networkMode != .off {
                            TextField("Network Name (SSID)", text: $config.ssid)
                                .textFieldStyle(.roundedBorder)
                            Picker("Security", selection: $config.securityMode) {
                                ForEach(WirelessSecurityMode.allCases, id: \.self) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            if config.securityMode != .none {
                                SecureField("Wireless Password (8-63 characters)", text: $passphraseText)
                                    .textFieldStyle(.roundedBorder)
                            }
                            Toggle("Create hidden network", isOn: $config.hiddenNetwork)
                        }
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                if config.networkMode == .create {
                    GroupBox("Additional Wireless Options") {
                        VStack(alignment: .leading, spacing: 12) {
                            TextField("Separate 5 GHz Network Name (optional)", text: $config.separate5GHzNetworkName)
                                .textFieldStyle(.roundedBorder)
                            Toggle("Enable guest network", isOn: $config.guestNetworkEnabled)
                            if config.guestNetworkEnabled {
                                TextField("Guest Network Name", text: $config.guestNetworkSSID)
                                    .textFieldStyle(.roundedBorder)
                            }
                            TextField("Country / Region Code", text: $config.countryCode)
                                .textFieldStyle(.roundedBorder)
                        }
                        .padding(8)
                    }
                    .disabled(!isAuthenticated)
                }

                GlassEffectContainer(spacing: 12) {
                    HStack {
                        Spacer()
                        Button("Review Changes") {
                            config.passphrase = passphraseText.isEmpty ? nil : SecretValue(passphraseText)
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
