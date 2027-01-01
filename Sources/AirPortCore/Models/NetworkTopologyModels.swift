import Foundation

public enum TopologyHealthStatus: String, Sendable, Equatable, Codable {
    case online
    case warning
    case offline

    public var displayName: String {
        switch self {
        case .online: return "Online"
        case .warning: return "Attention"
        case .offline: return "Offline"
        }
    }
}

public enum TopologyLinkMedium: String, Sendable, Equatable, Codable {
    case upstream
    case wiredEthernet
    case wireless

    public var displayName: String {
        switch self {
        case .upstream: return "Upstream"
        case .wiredEthernet: return "Ethernet"
        case .wireless: return "Wi-Fi"
        }
    }
}

public enum TopologyNodeKind: String, Sendable, Equatable, Codable {
    case internet
    case baseStation
}

public struct NetworkTopologyNode: Sendable, Equatable, Codable, Identifiable {
    public let id: String
    public let kind: TopologyNodeKind
    public let displayName: String
    public let modelLabel: String?
    public let airPlaySpeakerName: String?
    public let ipAddress: String?
    public let firmwareVersion: String?
    public let status: TopologyHealthStatus
    public let warningCount: Int
    public let connectionMedium: TopologyLinkMedium

    public init(
        id: String,
        kind: TopologyNodeKind,
        displayName: String,
        modelLabel: String? = nil,
        airPlaySpeakerName: String? = nil,
        ipAddress: String? = nil,
        firmwareVersion: String? = nil,
        status: TopologyHealthStatus,
        warningCount: Int = 0,
        connectionMedium: TopologyLinkMedium
    ) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.modelLabel = modelLabel
        self.airPlaySpeakerName = airPlaySpeakerName
        self.ipAddress = ipAddress
        self.firmwareVersion = firmwareVersion
        self.status = status
        self.warningCount = warningCount
        self.connectionMedium = connectionMedium
    }
}

public struct NetworkTopologyLink: Sendable, Equatable, Codable, Identifiable {
    public let id: String
    public let sourceID: String
    public let targetID: String
    public let medium: TopologyLinkMedium
    public let status: TopologyHealthStatus

    public init(
        sourceID: String,
        targetID: String,
        medium: TopologyLinkMedium,
        status: TopologyHealthStatus
    ) {
        self.id = "\(sourceID)->\(targetID)"
        self.sourceID = sourceID
        self.targetID = targetID
        self.medium = medium
        self.status = status
    }
}

public struct NetworkTopologyGraph: Sendable, Equatable {
    public static let internetNodeID = "internet"

    public let rootNode: NetworkTopologyNode
    public let deviceNodes: [NetworkTopologyNode]
    public let links: [NetworkTopologyLink]

    public init(
        rootNode: NetworkTopologyNode,
        deviceNodes: [NetworkTopologyNode],
        links: [NetworkTopologyLink]
    ) {
        self.rootNode = rootNode
        self.deviceNodes = deviceNodes
        self.links = links
    }

    public static func build(from stations: [AirPortBaseStation]) -> NetworkTopologyGraph {
        let rootStatus: TopologyHealthStatus = stations.contains(where: { $0.healthStatus == .warning || $0.healthStatus == .unsupported })
            ? .warning
            : .online
        let root = NetworkTopologyNode(
            id: internetNodeID,
            kind: .internet,
            displayName: "Internet / Upstream Router",
            status: rootStatus,
            warningCount: 0,
            connectionMedium: .upstream
        )

        var nodes: [NetworkTopologyNode] = []
        var links: [NetworkTopologyLink] = []

        for station in stations.sorted(by: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) {
            let status: TopologyHealthStatus
            switch station.healthStatus {
            case .healthy: status = .online
            case .warning, .unsupported: status = .warning
            case .offline: status = .offline
            }

            let medium: TopologyLinkMedium
            switch station.connectionPath {
            case .wifiClient, .wifiExtend:
                medium = .wireless
            case .ethernet, .unknown:
                medium = .wiredEthernet
            }

            let node = NetworkTopologyNode(
                id: station.id,
                kind: .baseStation,
                displayName: station.name,
                modelLabel: station.modelDisplayName,
                airPlaySpeakerName: station.airPlaySpeakerName,
                ipAddress: station.ipAddress,
                firmwareVersion: station.firmwareVersion,
                status: status,
                warningCount: station.warnings.count,
                connectionMedium: medium
            )
            nodes.append(node)
            links.append(NetworkTopologyLink(
                sourceID: internetNodeID,
                targetID: station.id,
                medium: medium,
                status: status
            ))
        }

        return NetworkTopologyGraph(rootNode: root, deviceNodes: nodes, links: links)
    }
}
