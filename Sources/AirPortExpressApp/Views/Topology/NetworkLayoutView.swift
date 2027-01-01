import SwiftUI
import AirPortCore

public struct NetworkLayoutView: View {
    public let devices: [AirPortBaseStation]
    public let authenticatedDeviceIDs: Set<String>
    public let onSelectInMainWindow: (AirPortBaseStation) -> Void
    public let onRefresh: () -> Void
    public let onConfigureOther: () -> Void

    @State private var selectedNodeID: String?

    public init(
        devices: [AirPortBaseStation],
        authenticatedDeviceIDs: Set<String>,
        onSelectInMainWindow: @escaping (AirPortBaseStation) -> Void,
        onRefresh: @escaping () -> Void,
        onConfigureOther: @escaping () -> Void
    ) {
        self.devices = devices
        self.authenticatedDeviceIDs = authenticatedDeviceIDs
        self.onSelectInMainWindow = onSelectInMainWindow
        self.onRefresh = onRefresh
        self.onConfigureOther = onConfigureOther
    }

    public var body: some View {
        let graph = NetworkTopologyGraph.build(from: devices)

        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Network Layout")
                        .font(.title3.weight(.semibold))
                    Text(devices.isEmpty ? "No AirPort base stations discovered yet." : "\(devices.count) base station\(devices.count == 1 ? "" : "s") discovered")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Configure Other...", action: onConfigureOther)
                    .buttonStyle(.bordered)
                Button {
                    onRefresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider()

            ScrollView {
                VStack(spacing: 0) {
                    upstreamNodeCard(graph.rootNode)
                        .padding(.top, 28)

                    if graph.deviceNodes.isEmpty {
                        VStack(spacing: 10) {
                            Rectangle()
                                .fill(Color.secondary.opacity(0.35))
                                .frame(width: 2, height: 34)

                            VStack(spacing: 8) {
                                Image(systemName: "wifi.exclamationmark")
                                    .font(.title2)
                                    .foregroundStyle(.secondary)
                                Text("No AirPort Base Stations Found")
                                    .font(.headline)
                                Text("Ensure your AirPort Express is powered on and connected to this network, or connect directly by IP address.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: 340)
                                HStack(spacing: 10) {
                                    Button("Refresh", action: onRefresh)
                                    Button("Configure Other...", action: onConfigureOther)
                                }
                                .padding(.top, 4)
                            }
                            .padding(20)
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .padding(.bottom, 28)
                    } else {
                        topologyBranches(graph: graph)
                            .padding(.bottom, 32)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
            }

            Divider()

            HStack(spacing: 18) {
                legendItem(color: .green, dashed: false, label: "Wired Ethernet")
                legendItem(color: .blue, dashed: true, label: "Wireless Link")
                Spacer()
                HStack(spacing: 12) {
                    statusLegend(color: .green, label: "Online")
                    statusLegend(color: .orange, label: "Attention")
                    statusLegend(color: .secondary, label: "Offline")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private func upstreamNodeCard(_ node: NetworkTopologyNode) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.16))
                    .frame(width: 54, height: 54)
                Image(systemName: "globe")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(Color.accentColor)
            }
            Text(node.displayName)
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor(node.status))
                    .frame(width: 7, height: 7)
                Text(node.status.displayName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func topologyBranches(graph: NetworkTopologyGraph) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.secondary.opacity(0.45))
                .frame(width: 2, height: 28)

            HStack(alignment: .top, spacing: 24) {
                ForEach(graph.deviceNodes) { node in
                    let link = graph.links.first { $0.targetID == node.id }
                    let station = devices.first { $0.id == node.id }
                    VStack(spacing: 0) {
                        linkConnector(medium: link?.medium ?? .wiredEthernet, status: node.status)
                        deviceNodeCard(node: node, station: station)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func linkConnector(medium: TopologyLinkMedium, status: TopologyHealthStatus) -> some View {
        let color: Color = status == .offline ? .secondary : (medium == .wireless ? .blue : .green)
        VStack(spacing: 4) {
            Canvas { context, size in
                var path = Path()
                path.move(to: CGPoint(x: size.width / 2, y: 0))
                path.addLine(to: CGPoint(x: size.width / 2, y: size.height))
                let style = StrokeStyle(
                    lineWidth: 2,
                    dash: medium == .wireless ? [5, 4] : []
                )
                context.stroke(path, with: .color(color.opacity(0.85)), style: style)
            }
            .frame(width: 12, height: 42)

            Label(medium.displayName, systemImage: medium == .wireless ? "wifi" : "cable.connector")
                .font(.caption2.weight(.medium))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(color.opacity(0.12), in: Capsule())
                .padding(.bottom, 6)
        }
    }

    @ViewBuilder
    private func deviceNodeCard(node: NetworkTopologyNode, station: AirPortBaseStation?) -> some View {
        let isAuthed = authenticatedDeviceIDs.contains(node.id)
        let isSelected = selectedNodeID == node.id

        Button {
            selectedNodeID = node.id
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(statusColor(node.status).opacity(0.14))
                        .frame(width: 52, height: 52)
                    Image(systemName: (station?.capabilities.supportsAirPlay ?? false) ? "airplayaudio" : "wifi.router")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(statusColor(node.status))
                }

                Text(node.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let speaker = node.airPlaySpeakerName, !speaker.isEmpty {
                    Text(speaker)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let model = node.modelLabel {
                    Text(model)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor(node.status))
                        .frame(width: 7, height: 7)
                    Text(node.status.displayName)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                    if isAuthed {
                        Text("Connected")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
            .padding(14)
            .frame(width: 196)
            .background(
                isSelected ? Color.accentColor.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? Color.accentColor.opacity(0.6) : Color.primary.opacity(0.10), lineWidth: isSelected ? 1.4 : 0.8)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .popover(isPresented: Binding(
            get: { selectedNodeID == node.id },
            set: { if !$0 && selectedNodeID == node.id { selectedNodeID = nil } }
        ), arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Text(node.displayName)
                    .font(.headline)
                if let speaker = node.airPlaySpeakerName, !speaker.isEmpty {
                    detailRow("AirPlay Speaker", speaker)
                }
                if let ip = node.ipAddress {
                    detailRow("IP Address", ip)
                }
                if let fw = node.firmwareVersion {
                    detailRow("Firmware", fw)
                }
                detailRow("Connection", node.connectionMedium.displayName)
                detailRow("Status", node.status.displayName)
                if node.warningCount > 0 {
                    detailRow("Warnings", "\(node.warningCount)")
                }

                Divider()

                HStack {
                    Spacer()
                    if let station {
                        Button("Open in Main Window") {
                            selectedNodeID = nil
                            onSelectInMainWindow(station)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .padding(14)
            .frame(width: 260)
        }
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.weight(.medium))
        }
    }

    private func legendItem(color: Color, dashed: Bool, label: String) -> some View {
        HStack(spacing: 6) {
            Canvas { context, size in
                var path = Path()
                path.move(to: CGPoint(x: 0, y: size.height / 2))
                path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2, dash: dashed ? [4, 3] : []))
            }
            .frame(width: 24, height: 8)
            Text(label)
        }
    }

    private func statusLegend(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
        }
    }

    private func statusColor(_ status: TopologyHealthStatus) -> Color {
        switch status {
        case .online: return .green
        case .warning: return .orange
        case .offline: return .secondary
        }
    }
}
