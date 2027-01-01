import Foundation
import Testing
@testable import AirPortCore

@Suite("Network Topology Tests")
struct NetworkTopologyTests {
    @Test("Builds empty topology graph with upstream node only")
    func emptyGraph() {
        let graph = NetworkTopologyGraph.build(from: [])
        #expect(graph.rootNode.id == NetworkTopologyGraph.internetNodeID)
        #expect(graph.rootNode.status == .online)
        #expect(graph.deviceNodes.isEmpty)
        #expect(graph.links.isEmpty)
    }

    @Test("Distinguishes wired Ethernet and wireless links, warnings, and AirPlay names")
    func wiredWirelessAndWarnings() {
        let wired = AirPortBaseStation(
            id: "00:11:22:33:44:55",
            name: "Studio Express",
            modelIdentifier: "AirPort10,115",
            ipAddress: "10.0.1.20",
            macAddress: "00:11:22:33:44:55",
            firmwareVersion: "7.8.1",
            airPlaySpeakerName: "Studio Speakers",
            connectionPath: .ethernet
        )
        let wirelessWarning = AirPortBaseStation(
            id: "00:11:22:33:44:66",
            name: "Loft Express",
            modelIdentifier: "AirPort10,115",
            ipAddress: "10.0.1.21",
            macAddress: "00:11:22:33:44:66",
            firmwareVersion: "7.8.1",
            airPlaySpeakerName: "Loft Audio",
            connectionPath: .wifiClient,
            warnings: [
                DeviceWarning(code: "WEAK_SIGNAL", severity: .caution, title: "Weak Signal", explanation: "Signal is low.")
            ]
        )

        let graph = NetworkTopologyGraph.build(from: [wired, wirelessWarning])
        #expect(graph.deviceNodes.count == 2)
        #expect(graph.links.count == 2)
        #expect(graph.rootNode.status == .warning)

        let loft = graph.deviceNodes.first { $0.id == "00:11:22:33:44:66" }
        #expect(loft?.status == .warning)
        #expect(loft?.connectionMedium == .wireless)
        #expect(loft?.airPlaySpeakerName == "Loft Audio")
        #expect(loft?.warningCount == 1)

        let studio = graph.deviceNodes.first { $0.id == "00:11:22:33:44:55" }
        #expect(studio?.status == .online)
        #expect(studio?.connectionMedium == .wiredEthernet)
        #expect(studio?.airPlaySpeakerName == "Studio Speakers")
    }
}
