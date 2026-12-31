import Foundation

public struct SNMPConfiguration: Sendable, Equatable {
    public var isEnabled: Bool
    public var communityString: SecretValue?
    public var allowOverWAN: Bool

    public init(isEnabled: Bool = false, communityString: SecretValue? = nil, allowOverWAN: Bool = false) {
        self.isEnabled = isEnabled
        self.communityString = communityString
        self.allowOverWAN = allowOverWAN
    }
}

public struct RemoteSyslogConfiguration: Sendable, Equatable, Codable {
    public var isEnabled: Bool
    public var serverHost: String
    public var port: UInt16
    public var minimumLevel: String

    public init(isEnabled: Bool = false, serverHost: String = "", port: UInt16 = 514, minimumLevel: String = "Warning") {
        self.isEnabled = isEnabled
        self.serverHost = serverHost
        self.port = port
        self.minimumLevel = minimumLevel
    }
}

public enum StatusLEDMode: UInt32, Sendable, Equatable, Codable, CaseIterable {
    case normal = 1
    case activityFlash = 2
    case off = 0

    public var displayName: String {
        switch self {
        case .normal: return "Standard (Green/Amber)"
        case .activityFlash: return "Flash on Activity"
        case .off: return "Off"
        }
    }
}

public struct WirelessRadioTuning: Sendable, Equatable, Codable {
    public var transmitPowerPercent: Int
    public var multicastRateMbps: Int
    public var interferenceRobustness: Bool

    public init(transmitPowerPercent: Int = 100, multicastRateMbps: Int = 11, interferenceRobustness: Bool = false) {
        self.transmitPowerPercent = min(max(transmitPowerPercent, 10), 100)
        self.multicastRateMbps = multicastRateMbps
        self.interferenceRobustness = interferenceRobustness
    }
}

public struct EthernetPortSettings: Sendable, Equatable, Codable {
    public var speedDuplex: String

    public init(speedDuplex: String = "Automatic") {
        self.speedDuplex = speedDuplex
    }
}

public struct StaticRoute: Sendable, Equatable, Codable, Identifiable {
    public var id: String { "\(destinationCIDR)-\(gateway)" }
    public var destinationCIDR: String
    public var gateway: String
    public var interfaceName: String

    public init(destinationCIDR: String, gateway: String, interfaceName: String = "LAN") {
        self.destinationCIDR = destinationCIDR
        self.gateway = gateway
        self.interfaceName = interfaceName
    }
}

public struct RawPropertyEntry: Sendable, Equatable, Codable, Identifiable {
    public var id: String { key }
    public let key: String
    public let label: String
    public let summary: String
    public let typeName: String
    public let displayValue: String
    public let isSensitive: Bool
    public let isReadOnly: Bool

    public init(
        key: String,
        label: String = "",
        summary: String = "",
        typeName: String,
        displayValue: String,
        isSensitive: Bool,
        isReadOnly: Bool = false
    ) {
        self.key = key
        self.label = label
        self.summary = summary
        self.typeName = typeName
        self.displayValue = isSensitive ? "[REDACTED]" : displayValue
        self.isSensitive = isSensitive
        self.isReadOnly = isReadOnly
    }
}

public struct AdvancedConfiguration: Sendable, Equatable {
    public var snmp: SNMPConfiguration
    public var remoteSyslog: RemoteSyslogConfiguration
    public var statusLEDMode: StatusLEDMode
    public var radioTuning: WirelessRadioTuning
    public var ethernetPort: EthernetPortSettings
    public var staticRoutes: [StaticRoute]
    public var rawProperties: [RawPropertyEntry]

    public init(
        snmp: SNMPConfiguration = SNMPConfiguration(),
        remoteSyslog: RemoteSyslogConfiguration = RemoteSyslogConfiguration(),
        statusLEDMode: StatusLEDMode = .normal,
        radioTuning: WirelessRadioTuning = WirelessRadioTuning(),
        ethernetPort: EthernetPortSettings = EthernetPortSettings(),
        staticRoutes: [StaticRoute] = [],
        rawProperties: [RawPropertyEntry] = []
    ) {
        self.snmp = snmp
        self.remoteSyslog = remoteSyslog
        self.statusLEDMode = statusLEDMode
        self.radioTuning = radioTuning
        self.ethernetPort = ethernetPort
        self.staticRoutes = staticRoutes
        self.rawProperties = rawProperties
    }
}
