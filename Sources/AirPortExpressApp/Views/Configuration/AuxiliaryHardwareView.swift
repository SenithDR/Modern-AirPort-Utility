import SwiftUI
import AirPortCore

public struct AuxiliaryHardwareView: View {
    public let station: AirPortBaseStation
    @Binding public var config: AuxiliaryHardwareConfiguration
    public let isAuthenticated: Bool

    public init(station: AirPortBaseStation, config: Binding<AuxiliaryHardwareConfiguration>, isAuthenticated: Bool) {
        self.station = station
        self._config = config
        self.isAuthenticated = isAuthenticated
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Printers and Disks")
                        .font(.title2.weight(.semibold))
                    Text("Hardware options available for \(station.modelDisplayName).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if station.capabilities.supportsUSBPrinter {
                    GroupBox("USB Printer Sharing") {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("Share connected USB printer over Bonjour", isOn: $config.printerSharingEnabled)
                            TextField("Printer Name", text: $config.printerName)
                                .textFieldStyle(.roundedBorder)
                                .disabled(!config.printerSharingEnabled)
                            if station.capabilities.supportsWPS {
                                Toggle("Enable WPS Printer Setup", isOn: $config.wpsEnabled)
                            }
                        }
                        .padding(8)
                    }
                    .disabled(!isAuthenticated)
                }

                if station.capabilities.supportsDisksAndFileSharing {
                    GroupBox("Disks and File Sharing") {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("Enable file sharing", isOn: $config.diskSharingEnabled)
                            TextField("Secure Shared Disks", text: $config.diskShareSecureMode)
                                .textFieldStyle(.roundedBorder)
                                .disabled(!config.diskSharingEnabled)
                        }
                        .padding(8)
                    }
                    .disabled(!isAuthenticated)
                } else {
                    GroupBox("Disks and File Sharing") {
                        Text("Disk sharing is only available on AirPort Extreme and Time Capsule models.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                    }
                }
            }
            .padding(24)
        }
    }
}
