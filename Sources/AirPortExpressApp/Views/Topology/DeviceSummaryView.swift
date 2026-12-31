import SwiftUI
import AirPortCore

public struct DeviceSummaryView: View {
    public let station: AirPortBaseStation
    public let isAuthenticated: Bool
    public let clients: [ConnectedClient]
    public let onConnectTapped: () -> Void

    public init(
        station: AirPortBaseStation,
        isAuthenticated: Bool,
        clients: [ConnectedClient],
        onConnectTapped: @escaping () -> Void
    ) {
        self.station = station
        self.isAuthenticated = isAuthenticated
        self.clients = clients
        self.onConnectTapped = onConnectTapped
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 14) {
                    Image(systemName: station.capabilities.supportsAirPlay ? "airplayaudio" : "wifi.router")
                        .font(.system(size: 36))
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(station.name)
                            .font(.title2.weight(.semibold))
                        Text(station.modelDisplayName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !isAuthenticated {
                        Button("Authenticate", action: onConnectTapped)
                            .buttonStyle(.borderedProminent)
                    } else {
                        Label("Read-Only Session", systemImage: "lock.open")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.quaternary, in: Capsule())
                    }
                }

                if !station.warnings.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Status Notices")
                            .font(.headline)
                        ForEach(station.warnings) { warning in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: warning.severity == .critical ? "exclamationmark.octagon" : "info.circle")
                                    .foregroundStyle(warning.severity == .critical ? .red : .orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(warning.title)
                                        .font(.subheadline.weight(.medium))
                                    Text(warning.explanation)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                GroupBox("Device Overview") {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                        GridRow {
                            Text("Status").foregroundStyle(.secondary)
                            Text(station.healthStatus.displayName)
                        }
                        GridRow {
                            Text("IP / Address").foregroundStyle(.secondary)
                            Text(station.ipAddress).textSelection(.enabled)
                        }
                        GridRow {
                            Text("Firmware").foregroundStyle(.secondary)
                            Text(station.firmwareVersion)
                        }
                        GridRow {
                            Text("Connection Path").foregroundStyle(.secondary)
                            Text(station.connectionPath.displayName)
                        }
                        if let speaker = station.airPlaySpeakerName {
                            GridRow {
                                Text("AirPlay Speaker").foregroundStyle(.secondary)
                                Text(speaker)
                            }
                        }
                        if let mac = station.macAddress {
                            GridRow {
                                Text("MAC Address").foregroundStyle(.secondary)
                                Text(mac).textSelection(.enabled)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }

                GroupBox("Connected Clients") {
                    if clients.isEmpty {
                        Text(isAuthenticated ? "No active wireless or guest clients reported." : "Authenticate with this base station to view connected clients.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(6)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(clients) { client in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(client.name ?? client.macAddress)
                                            .font(.subheadline.weight(.medium))
                                        Text("\(client.ipAddress ?? "No IP") - \(client.interfaceType)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if let rssi = client.signalStrengthRSSI {
                                        Text("\(rssi) dBm")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .padding(6)
                    }
                }
            }
            .padding(24)
        }
    }
}
