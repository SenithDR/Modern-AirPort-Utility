import SwiftUI
import AirPortCore

public struct AirPlayDiagnosticsView: View {
    public let diagnostics: AirPlayEndpointDiagnostics?
    public let onRefresh: () -> Void

    public init(diagnostics: AirPlayEndpointDiagnostics?, onRefresh: @escaping () -> Void) {
        self.diagnostics = diagnostics
        self.onRefresh = onRefresh
    }

    public var body: some View {
        GroupBox("AirPlay 2 Endpoint Diagnostics (Read-Only)") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Live advertised Bonjour status for this speaker.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Refresh", action: onRefresh)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }

                if let diagnostics {
                    Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                        GridRow {
                            Text("Reachable").foregroundStyle(.secondary)
                            Text(diagnostics.serviceReachable ? "Yes" : "No")
                        }
                        GridRow {
                            Text("Speaker Name").foregroundStyle(.secondary)
                            Text(diagnostics.advertisedSpeakerName ?? "Not advertised")
                        }
                        GridRow {
                            Text("Access Control").foregroundStyle(.secondary)
                            Text(diagnostics.accessControlSummary)
                        }
                        if let proto = diagnostics.protocolVersion {
                            GridRow {
                                Text("Protocol Version").foregroundStyle(.secondary)
                                Text(proto)
                            }
                        }
                        if let build = diagnostics.firmwareBuild {
                            GridRow {
                                Text("Firmware Build").foregroundStyle(.secondary)
                                Text(build)
                            }
                        }
                        if let raop = diagnostics.raopIdentifier {
                            GridRow {
                                Text("RAOP Identifier").foregroundStyle(.secondary)
                                Text(raop).textSelection(.enabled)
                            }
                        }
                    }
                    .font(.caption)
                } else {
                    Text("Select Refresh to inspect live AirPlay 2 discovery metadata.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
        }
    }
}
