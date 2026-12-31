import Foundation
import AirPortCore

@main
struct AirPortCLIMain {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        let command = args.first ?? "discover"

        switch command {
        case "discover":
            let provider = NetworkDiscoveryProvider()
            print("Scanning local network for AirPort base stations (read-only)...")
            let stream = provider.discoverBaseStations()
            let task = Task {
                var latest: [AirPortBaseStation] = []
                for await stations in stream {
                    latest = stations
                }
                return latest
            }
            try? await Task.sleep(for: .seconds(3))
            task.cancel()
            let found = await task.value
            if found.isEmpty {
                print("No AirPort base stations discovered within 3 seconds.")
            } else {
                for s in found {
                    let speaker = s.airPlaySpeakerName.map { " | AirPlay: \($0)" } ?? ""
                    print("- \(s.name) | \(s.modelDisplayName) | Firmware \(s.firmwareVersion) | \(s.ipAddress)\(speaker)")
                }
            }
        case "status":
            guard args.count >= 2 else {
                print("Usage: AirPortCLI status <host>")
                return
            }
            let provider = NetworkDiscoveryProvider()
            if let station = try? await provider.resolveDirect(host: args[1], port: ACPPacket.defaultPort) {
                print("Target: \(station.ipAddress) (ACP port \(ACPPacket.defaultPort))")
                print("Model support baseline: AirPort firmware 7.x or newer")
            }
        case "help", "--help", "-h":
            print("""
            AirPortCLI - Read-only discovery and diagnostics helper
            Commands:
              discover        Scan local network for AirPort base stations and AirPlay 2 speakers
              status <host>   Resolve target host for direct ACP connection
              help            Show this help message
            """)
        default:
            print("Unknown command: \(command). Run 'AirPortCLI help' for usage.")
        }
    }
}
