import SwiftUI
import AirPortCore

public struct InternetSettingsView: View {
    @Binding public var config: InternetConfiguration
    public let isAuthenticated: Bool
    public let onReviewChanges: () -> Void
    @State private var dnsText: String = ""

    public init(config: Binding<InternetConfiguration>, isAuthenticated: Bool, onReviewChanges: @escaping () -> Void) {
        self._config = config
        self.isAuthenticated = isAuthenticated
        self.onReviewChanges = onReviewChanges
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Internet")
                        .font(.title2.weight(.semibold))
                    Text("Configure how this base station obtains an IP address and resolves domain names.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                GroupBox("Connection Method") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Connect Using", selection: $config.connectionMethod) {
                            ForEach(InternetConnectionMethod.allCases, id: \.self) { method in
                                Text(method.displayName).tag(method)
                            }
                        }

                        if config.connectionMethod == .staticIP {
                            TextField("IPv4 Address", text: $config.ipv4Address)
                                .textFieldStyle(.roundedBorder)
                            TextField("Subnet Mask", text: $config.subnetMask)
                                .textFieldStyle(.roundedBorder)
                            TextField("Router Address", text: $config.routerAddress)
                                .textFieldStyle(.roundedBorder)
                        }

                        if config.connectionMethod == .pppoe {
                            TextField("PPPoE Account Name", text: $config.pppoeAccountName)
                                .textFieldStyle(.roundedBorder)
                        }

                        TextField("DNS Servers (comma-separated)", text: $dnsText)
                            .textFieldStyle(.roundedBorder)
                        TextField("Domain Name (optional)", text: $config.domainName)
                            .textFieldStyle(.roundedBorder)

                        Picker("IPv6 Mode", selection: $config.ipv6Mode) {
                            ForEach(IPv6Mode.allCases, id: \.self) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                GlassEffectContainer(spacing: 12) {
                    HStack {
                        Spacer()
                        Button("Review Changes") {
                            config.dnsServers = dnsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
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
        .onAppear {
            dnsText = config.dnsServers.joined(separator: ", ")
        }
    }
}
