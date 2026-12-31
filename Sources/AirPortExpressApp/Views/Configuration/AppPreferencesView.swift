import SwiftUI

public struct AppPreferencesView: View {
    @Binding public var backgroundMonitoringEnabled: Bool
    @State private var webUIEnabled: Bool = false
    @State private var webUIPassword: String = ""
    @State private var allowHTTP: Bool = false

    public init(backgroundMonitoringEnabled: Binding<Bool>) {
        self._backgroundMonitoringEnabled = backgroundMonitoringEnabled
    }

    public var body: some View {
        Form {
            Section("Monitoring") {
                Toggle("Monitor AirPort base stations for status warnings and outages", isOn: $backgroundMonitoringEnabled)
                Text("Error-only backend logging retains redacted diagnostic entries for up to 14 days (10 MB maximum).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Password-Protected Web UI (Phase 2)") {
                Toggle("Enable local network Web UI console", isOn: $webUIEnabled)
                if webUIEnabled {
                    SecureField("Web UI Access Password", text: $webUIPassword)
                    Toggle("Allow plain HTTP (reverse proxy or localhost only)", isOn: $allowHTTP)
                    Text("HTTPS is enabled by default to protect credentials across your local network.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 280)
        .padding()
    }
}
