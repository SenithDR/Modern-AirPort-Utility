import SwiftUI
import AirPortCore

public struct NetworkSettingsView: View {
    @Binding public var config: NetworkConfiguration
    public let isAuthenticated: Bool
    public let onReviewChanges: () -> Void

    public init(config: Binding<NetworkConfiguration>, isAuthenticated: Bool, onReviewChanges: @escaping () -> Void) {
        self._config = config
        self.isAuthenticated = isAuthenticated
        self.onReviewChanges = onReviewChanges
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Network")
                        .font(.title2.weight(.semibold))
                    Text("Use Off (Bridge Mode) when your AirPort Express is connected to an existing main router.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                GroupBox("Router Mode") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Router Mode", selection: $config.routerMode) {
                            ForEach(RouterMode.allCases, id: \.self) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }

                        if config.routerMode != .bridgeMode {
                            TextField("DHCP Range Start", text: $config.dhcpRangeStart)
                                .textFieldStyle(.roundedBorder)
                            TextField("DHCP Range End", text: $config.dhcpRangeEnd)
                                .textFieldStyle(.roundedBorder)
                            Stepper("DHCP Lease: \(config.dhcpLeaseMinutes) minutes", value: $config.dhcpLeaseMinutes, in: 10...10080, step: 60)
                        }

                        Toggle("Enable NAT Port Mapping Protocol", isOn: $config.natPMPEnabled)
                        Toggle("Enable IGMP Snooping", isOn: $config.igmpSnoopingEnabled)
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                GroupBox("Reservations, Port Mappings, and Access Control") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("DHCP Reservations: \(config.dhcpReservations.count)")
                            .font(.subheadline)
                        Text("Port Mapping Rules: \(config.portMappings.count)")
                            .font(.subheadline)
                        Text("Access Control Entries: \(config.accessControlEntries.count)")
                            .font(.subheadline)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                }

                GlassEffectContainer(spacing: 12) {
                    HStack {
                        Spacer()
                        Button("Review Changes", action: onReviewChanges)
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
