import SwiftUI
import AirPortCore

public struct TopologyView: View {
    public let devices: [AirPortBaseStation]
    @Binding public var selectedDeviceID: String?
    public let onConfigureOther: () -> Void
    public let onRefresh: () -> Void

    public init(
        devices: [AirPortBaseStation],
        selectedDeviceID: Binding<String?>,
        onConfigureOther: @escaping () -> Void,
        onRefresh: @escaping () -> Void
    ) {
        self.devices = devices
        self._selectedDeviceID = selectedDeviceID
        self.onConfigureOther = onConfigureOther
        self.onRefresh = onRefresh
    }

    public var body: some View {
        List(selection: $selectedDeviceID) {
            Section("AirPort Base Stations") {
                if devices.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("No devices found yet")
                            .font(.subheadline.weight(.medium))
                        Text("Ensure your AirPort Express is powered on and on the same network, or use Configure Other to connect by IP address.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                } else {
                    ForEach(devices) { station in
                        HStack(spacing: 10) {
                            Image(systemName: station.capabilities.supportsAirPlay ? "airplayaudio" : "wifi.router")
                                .font(.title3)
                                .foregroundStyle(statusColor(for: station.healthStatus))
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(station.name)
                                    .font(.body.weight(.medium))
                                Text(station.airPlaySpeakerName ?? station.modelDisplayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(statusColor(for: station.healthStatus))
                                        .frame(width: 7, height: 7)
                                    Text(station.healthStatus.displayName)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 3)
                        .tag(station.id)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("AirPortExpress")
        .safeAreaInset(edge: .bottom) {
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 8) {
                    Button(action: onConfigureOther) {
                        Label("Configure Other", systemImage: "plus.circle")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .glassEffect(.regular.interactive(), in: .capsule)

                    Spacer()

                    Button(action: onRefresh) {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .padding(6)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel("Refresh device list")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
        }
    }

    private func statusColor(for status: HealthStatus) -> Color {
        switch status {
        case .healthy: return .green
        case .warning: return .orange
        case .offline: return .secondary
        case .unsupported: return .red
        }
    }
}
