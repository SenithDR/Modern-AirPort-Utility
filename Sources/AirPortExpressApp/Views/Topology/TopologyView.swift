import SwiftUI
import AppKit
import AirPortCore

public struct TopologyView: View {
    public let devices: [AirPortBaseStation]
    @Binding public var selectedDeviceID: String?
    public let authenticatedDeviceIDs: Set<String>
    public let glassyStyle: Bool
    public let onConfigureOther: () -> Void
    public let onRefresh: () -> Void
    public let onOpenSettings: () -> Void

    @Environment(\.openWindow) private var openWindow
    @State private var hoveredFooterButton: String?

    public init(
        devices: [AirPortBaseStation],
        selectedDeviceID: Binding<String?>,
        authenticatedDeviceIDs: Set<String> = [],
        glassyStyle: Bool = true,
        onConfigureOther: @escaping () -> Void,
        onRefresh: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void = {}
    ) {
        self.devices = devices
        self._selectedDeviceID = selectedDeviceID
        self.authenticatedDeviceIDs = authenticatedDeviceIDs
        self.glassyStyle = glassyStyle
        self.onConfigureOther = onConfigureOther
        self.onRefresh = onRefresh
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("AirPort Base Stations")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.top, 8)

                if devices.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("No devices found yet")
                            .font(.subheadline.weight(.medium))
                        Text("Ensure your AirPort Express is powered on and on the same network, or use Configure Other to connect by IP address.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        glassyStyle ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.quaternary.opacity(0.45)),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                } else {
                    GlassEffectContainer(spacing: 8) {
                        VStack(spacing: 8) {
                            ForEach(devices) { station in
                                deviceCard(for: station)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 12)
        }
        .scrollContentBackground(.hidden)
        .background {
            if glassyStyle {
                BehindWindowGlassView(material: .sidebar, blendingMode: .behindWindow)
                    .ignoresSafeArea()
            }
        }
        .navigationTitle("Tarmac")
        .safeAreaInset(edge: .bottom) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button(action: onConfigureOther) {
                        Label("Configure Other", systemImage: "plus.circle")
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background {
                                if hoveredFooterButton == "configure" {
                                    Capsule().fill(Color.primary.opacity(0.12))
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.14)) {
                            hoveredFooterButton = hovering ? "configure" : (hoveredFooterButton == "configure" ? nil : hoveredFooterButton)
                        }
                    }
                    .glassEffect(.regular.interactive(), in: .capsule)

                    Spacer()

                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 34, height: 34)
                            .background {
                                if hoveredFooterButton == "settings" {
                                    Circle().fill(Color.primary.opacity(0.12))
                                }
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.14)) {
                            hoveredFooterButton = hovering ? "settings" : (hoveredFooterButton == "settings" ? nil : hoveredFooterButton)
                        }
                    }
                    .glassEffect(.regular.interactive(), in: .circle)
                    .help("Tarmac Settings")
                    .accessibilityLabel("Tarmac Settings")

                    Button {
                        openWindow(id: "network-layout")
                    } label: {
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                            .font(.system(size: 14, weight: .medium))
                            .frame(width: 34, height: 34)
                            .background {
                                if hoveredFooterButton == "layout" {
                                    Circle().fill(Color.primary.opacity(0.12))
                                }
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.14)) {
                            hoveredFooterButton = hovering ? "layout" : (hoveredFooterButton == "layout" ? nil : hoveredFooterButton)
                        }
                    }
                    .glassEffect(.regular.interactive(), in: .circle)
                    .help("Network Layout (Cmd+L)")
                    .accessibilityLabel("Network Layout")

                    Button(action: onRefresh) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 34, height: 34)
                            .background {
                                if hoveredFooterButton == "refresh" {
                                    Circle().fill(Color.primary.opacity(0.12))
                                }
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.14)) {
                            hoveredFooterButton = hovering ? "refresh" : (hoveredFooterButton == "refresh" ? nil : hoveredFooterButton)
                        }
                    }
                    .glassEffect(.regular.interactive(), in: .circle)
                    .help("Refresh device list")
                    .accessibilityLabel("Refresh device list")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
        }
    }

    @ViewBuilder
    private func deviceCard(for station: AirPortBaseStation) -> some View {
        let isSelected = selectedDeviceID == station.id
        let isAuthed = authenticatedDeviceIDs.contains(station.id)

        Button {
            selectedDeviceID = station.id
        } label: {
            HStack(spacing: 10) {
                Image(systemName: station.capabilities.supportsAirPlay ? "airplayaudio" : "wifi.router")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : statusColor(for: station.healthStatus))
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(station.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(station.airPlaySpeakerName ?? station.modelDisplayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(statusColor(for: station.healthStatus))
                            .frame(width: 7, height: 7)
                        Text(station.healthStatus.displayName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if isAuthed {
                            Text("Connected")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(isSelected ? Color.primary.opacity(0.85) : Color.accentColor)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected
                    ? Color.accentColor.opacity(glassyStyle ? 0.22 : 0.16)
                    : Color.clear,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isSelected
                            ? Color.accentColor.opacity(0.6)
                            : (glassyStyle ? Color.white.opacity(0.14) : Color.clear),
                        lineWidth: isSelected ? 1.2 : 0.6
                    )
            )
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .modifier(GlassyCardModifier(enabled: glassyStyle))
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

private struct GlassyCardModifier: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            content
        }
    }
}

private struct BehindWindowGlassView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}
