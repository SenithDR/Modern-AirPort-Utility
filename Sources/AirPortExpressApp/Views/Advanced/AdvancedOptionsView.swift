import SwiftUI
import AirPortCore

public struct AdvancedOptionsView: View {
    @Binding public var config: AdvancedConfiguration
    public let diagnostics: AirPlayEndpointDiagnostics?
    public let deviceLogs: [String]
    public let isAuthenticated: Bool
    public let onReviewChanges: () -> Void
    public let onRefreshDiagnostics: () -> Void
    public let onRefreshDeviceLogs: () -> Void
    public let onStageRawEdit: (String, ACPPropertyValue) -> Void

    @State private var snmpCommunityText: String = ""
    @State private var rawKey: String = ""
    @State private var rawValue: String = ""
    @State private var showRawInspector: Bool = false
    @State private var isHoveringRawHeader: Bool = false

    public init(
        config: Binding<AdvancedConfiguration>,
        diagnostics: AirPlayEndpointDiagnostics?,
        deviceLogs: [String],
        isAuthenticated: Bool,
        onReviewChanges: @escaping () -> Void,
        onRefreshDiagnostics: @escaping () -> Void,
        onRefreshDeviceLogs: @escaping () -> Void,
        onStageRawEdit: @escaping (String, ACPPropertyValue) -> Void
    ) {
        self._config = config
        self.diagnostics = diagnostics
        self.deviceLogs = deviceLogs
        self.isAuthenticated = isAuthenticated
        self.onReviewChanges = onReviewChanges
        self.onRefreshDiagnostics = onRefreshDiagnostics
        self.onRefreshDeviceLogs = onRefreshDeviceLogs
        self.onStageRawEdit = onStageRawEdit
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Advanced Options")
                        .font(.title2.weight(.semibold))
                    Text("Power-user controls omitted from modern Apple AirPort Utility. Standard settings remain unaffected unless changed here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                AirPlayDiagnosticsView(diagnostics: diagnostics, onRefresh: onRefreshDiagnostics)

                GroupBox("SNMP Monitoring") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Enable SNMP monitoring", isOn: $config.snmp.isEnabled)
                        SecureField("Community string (for example, public)", text: $snmpCommunityText)
                            .textFieldStyle(.roundedBorder)
                            .disabled(!config.snmp.isEnabled)
                        Toggle("Allow SNMP over WAN", isOn: $config.snmp.allowOverWAN)
                            .disabled(!config.snmp.isEnabled)
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                GroupBox("Remote Syslog and Status LED") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Forward device logs to remote syslog server", isOn: $config.remoteSyslog.isEnabled)
                        TextField("Syslog Server Host or IP", text: $config.remoteSyslog.serverHost)
                            .textFieldStyle(.roundedBorder)
                            .disabled(!config.remoteSyslog.isEnabled)
                        Picker("Status LED Behavior", selection: $config.statusLEDMode) {
                            ForEach(StatusLEDMode.allCases, id: \.self) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                GroupBox("Wireless Radio Tuning and Ethernet") {
                    VStack(alignment: .leading, spacing: 10) {
                        Stepper("Transmit Power: \(config.radioTuning.transmitPowerPercent)%", value: $config.radioTuning.transmitPowerPercent, in: 10...100, step: 10)
                        Stepper("Multicast Rate: \(config.radioTuning.multicastRateMbps) Mbps", value: $config.radioTuning.multicastRateMbps, in: 1...54)
                        Toggle("Enable interference robustness", isOn: $config.radioTuning.interferenceRobustness)
                        TextField("Ethernet Speed / Duplex", text: $config.ethernetPort.speedDuplex)
                            .textFieldStyle(.roundedBorder)
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                GroupBox("Device Log Viewer") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Latest diagnostic entries reported by the base station.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Load Logs", action: onRefreshDeviceLogs)
                                .disabled(!isAuthenticated)
                        }
                        if deviceLogs.isEmpty {
                            Text("No device logs loaded.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(deviceLogs.joined(separator: "\n"))
                                .font(.caption2.monospaced())
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(8)
                }

                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showRawInspector.toggle()
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(showRawInspector ? 90 : 0))
                            Text("Raw Configuration Property Inspector")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(config.rawProperties.count) properties")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(showRawInspector ? "Hide" : "Show")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.accentColor)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            isHoveringRawHeader ? Color.primary.opacity(0.06) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.14)) {
                            isHoveringRawHeader = hovering
                        }
                    }

                    if showRawInspector {
                        Divider()
                            .padding(.horizontal, 12)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Export a backup before editing raw properties. Sensitive keys are always masked.")
                                .font(.caption)
                                .foregroundStyle(.orange)

                            ForEach(config.rawProperties) { prop in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text(prop.key)
                                            .font(.caption.monospaced().weight(.semibold))
                                        if !prop.label.isEmpty && prop.label != prop.key {
                                            Text(prop.label)
                                                .font(.caption.weight(.medium))
                                        }
                                        Text(prop.typeName)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(prop.displayValue)
                                            .font(.caption.monospaced())
                                            .textSelection(.enabled)
                                    }
                                    if !prop.summary.isEmpty {
                                        Text(prop.summary)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }

                            Divider()
                            HStack {
                                TextField("4-char key", text: $rawKey)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 100)
                                TextField("Value", text: $rawValue)
                                    .textFieldStyle(.roundedBorder)
                                Button("Stage Raw Edit") {
                                    onStageRawEdit(rawKey, .string(rawValue))
                                }
                                .disabled(!isAuthenticated || rawKey.count != 4)
                            }
                        }
                        .padding(12)
                    }
                }
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                GlassEffectContainer(spacing: 12) {
                    HStack {
                        Spacer()
                        Button("Review Advanced Changes") {
                            if !snmpCommunityText.isEmpty {
                                config.snmp.communityString = SecretValue(snmpCommunityText)
                            }
                            onReviewChanges()
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(!isAuthenticated)
                    }
                }
            }
            .padding(24)
        }
    }
}
