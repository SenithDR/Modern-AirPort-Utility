import Foundation

public enum InternetConnectionMethod: String, Sendable, Equatable, Codable, CaseIterable {
    case dhcp
    case staticIP
    case pppoe

    public var displayName: String {
        switch self {
        case .dhcp: return "DHCP (Automatic)"
        case .staticIP: return "Static IP"
        case .pppoe: return "PPPoE"
        }
    }
}

public enum IPv6Mode: String, Sendable, Equatable, Codable, CaseIterable {
    case automatically
    case manually
    case linkLocalOnly

    public var displayName: String {
        switch self {
        case .automatically: return "Automatically"
        case .manually: return "Manually"
        case .linkLocalOnly: return "Link-Local Only"
        }
    }
}

public enum WirelessNetworkMode: UInt32, Sendable, Equatable, Codable, CaseIterable {
    case off = 0
    case create = 1
    case joinClient = 2
    case extend = 3

    public var displayName: String {
        switch self {
        case .off: return "Off (Ethernet Only)"
        case .create: return "Create a wireless network"
        case .joinClient: return "Join a wireless network"
        case .extend: return "Extend a wireless network"
        }
    }
}

public enum WirelessSecurityMode: String, Sendable, Equatable, Codable, CaseIterable {
    case none
    case wpa2Personal
    case wpaWpa2Personal
    case wpa2Enterprise

    public var displayName: String {
        switch self {
        case .none: return "None"
        case .wpa2Personal: return "WPA2 Personal"
        case .wpaWpa2Personal: return "WPA/WPA2 Personal"
        case .wpa2Enterprise: return "WPA2 Enterprise"
        }
    }
}

public enum RouterMode: UInt32, Sendable, Equatable, Codable, CaseIterable {
    case bridgeMode = 0
    case dhcpOnly = 1
    case dhcpAndNAT = 2

    public var displayName: String {
        switch self {
        case .bridgeMode: return "Off (Bridge Mode)"
        case .dhcpOnly: return "DHCP Only"
        case .dhcpAndNAT: return "DHCP and NAT"
        }
    }
}

public struct DHCPReservation: Sendable, Equatable, Codable, Identifiable {
    public var id: String { "\(macAddress)-\(ipv4Address)" }
    public var description: String
    public var macAddress: String
    public var ipv4Address: String

    public init(description: String, macAddress: String, ipv4Address: String) {
        self.description = description
        self.macAddress = macAddress
        self.ipv4Address = ipv4Address
    }
}

public struct PortMappingRule: Sendable, Equatable, Codable, Identifiable {
    public var id: String { "\(description)-\(privateIP)-\(publicTCP ?? 0)" }
    public var description: String
    public var publicUDP: UInt16?
    public var publicTCP: UInt16?
    public var privateIP: String
    public var privateUDP: UInt16?
    public var privateTCP: UInt16?

    public init(
        description: String,
        publicUDP: UInt16? = nil,
        publicTCP: UInt16? = nil,
        privateIP: String,
        privateUDP: UInt16? = nil,
        privateTCP: UInt16? = nil
    ) {
        self.description = description
        self.publicUDP = publicUDP
        self.publicTCP = publicTCP
        self.privateIP = privateIP
        self.privateUDP = privateUDP
        self.privateTCP = privateTCP
    }
}

public struct AccessControlEntry: Sendable, Equatable, Codable, Identifiable {
    public var id: String { macAddress }
    public var macAddress: String
    public var description: String
    public var schedule: String

    public init(macAddress: String, description: String, schedule: String = "No Access") {
        self.macAddress = macAddress
        self.description = description
        self.schedule = schedule
    }
}

public struct BaseStationConfiguration: Sendable, Equatable {
    public var name: String
    public var hasBaseStationPassword: Bool
    public var newPassword: SecretValue?
    public var allowSetupOverWAN: Bool
    public var timeZoneIdentifier: String
    public var ntpServer: String
    public var saveDiagnosticsAndUsage: Bool
    public var rememberPasswordInOSStore: Bool

    public init(
        name: String = "",
        hasBaseStationPassword: Bool = true,
        newPassword: SecretValue? = nil,
        allowSetupOverWAN: Bool = false,
        timeZoneIdentifier: String = TimeZone.current.identifier,
        ntpServer: String = "time.apple.com",
        saveDiagnosticsAndUsage: Bool = false,
        rememberPasswordInOSStore: Bool = false
    ) {
        self.name = name
        self.hasBaseStationPassword = hasBaseStationPassword
        self.newPassword = newPassword
        self.allowSetupOverWAN = allowSetupOverWAN
        self.timeZoneIdentifier = timeZoneIdentifier
        self.ntpServer = ntpServer
        self.saveDiagnosticsAndUsage = saveDiagnosticsAndUsage
        self.rememberPasswordInOSStore = rememberPasswordInOSStore
    }

    public func validate() throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.count > 63 {
            throw UserFacingError.invalidInput(field: "Base Station Name", reason: "Name must be between 1 and 63 characters.")
        }
        if let pw = newPassword, !pw.isEmpty && pw.unsafeRawValue.count < 4 {
            throw UserFacingError.invalidInput(field: "Base Station Password", reason: "Use at least 4 characters.")
        }
    }
}

public struct InternetConfiguration: Sendable, Equatable {
    public var connectionMethod: InternetConnectionMethod
    public var ipv4Address: String
    public var subnetMask: String
    public var routerAddress: String
    public var dnsServers: [String]
    public var domainName: String
    public var pppoeAccountName: String
    public var pppoePassword: SecretValue?
    public var ipv6Mode: IPv6Mode

    public init(
        connectionMethod: InternetConnectionMethod = .dhcp,
        ipv4Address: String = "",
        subnetMask: String = "255.255.255.0",
        routerAddress: String = "",
        dnsServers: [String] = [],
        domainName: String = "",
        pppoeAccountName: String = "",
        pppoePassword: SecretValue? = nil,
        ipv6Mode: IPv6Mode = .automatically
    ) {
        self.connectionMethod = connectionMethod
        self.ipv4Address = ipv4Address
        self.subnetMask = subnetMask
        self.routerAddress = routerAddress
        self.dnsServers = dnsServers
        self.domainName = domainName
        self.pppoeAccountName = pppoeAccountName
        self.pppoePassword = pppoePassword
        self.ipv6Mode = ipv6Mode
    }

    public func validate() throws {
        if connectionMethod == .staticIP {
            guard IPAddressValidator.isValidIPv4(ipv4Address) else {
                throw UserFacingError.invalidInput(field: "IPv4 Address", reason: "Enter a valid IPv4 address (for example, 10.0.1.1).")
            }
            guard IPAddressValidator.isValidIPv4(subnetMask) else {
                throw UserFacingError.invalidInput(field: "Subnet Mask", reason: "Enter a valid subnet mask (for example, 255.255.255.0).")
            }
            if !routerAddress.isEmpty && !IPAddressValidator.isValidIPv4(routerAddress) {
                throw UserFacingError.invalidInput(field: "Router Address", reason: "Enter a valid IPv4 router address.")
            }
        }
        for dns in dnsServers where !dns.isEmpty && !IPAddressValidator.isValidIPv4(dns) {
            throw UserFacingError.invalidInput(field: "DNS Server", reason: "Enter a valid IPv4 DNS address (\(dns)).")
        }
    }
}

public struct WirelessConfiguration: Sendable, Equatable {
    public var networkMode: WirelessNetworkMode
    public var ssid: String
    public var securityMode: WirelessSecurityMode
    public var passphrase: SecretValue?
    public var separate5GHzNetworkName: String
    public var guestNetworkEnabled: Bool
    public var guestNetworkSSID: String
    public var countryCode: String
    public var channel24GHz: Int?
    public var channel5GHz: Int?
    public var hiddenNetwork: Bool

    public init(
        networkMode: WirelessNetworkMode = .off,
        ssid: String = "",
        securityMode: WirelessSecurityMode = .wpa2Personal,
        passphrase: SecretValue? = nil,
        separate5GHzNetworkName: String = "",
        guestNetworkEnabled: Bool = false,
        guestNetworkSSID: String = "",
        countryCode: String = "US",
        channel24GHz: Int? = nil,
        channel5GHz: Int? = nil,
        hiddenNetwork: Bool = false
    ) {
        self.networkMode = networkMode
        self.ssid = ssid
        self.securityMode = securityMode
        self.passphrase = passphrase
        self.separate5GHzNetworkName = separate5GHzNetworkName
        self.guestNetworkEnabled = guestNetworkEnabled
        self.guestNetworkSSID = guestNetworkSSID
        self.countryCode = countryCode
        self.channel24GHz = channel24GHz
        self.channel5GHz = channel5GHz
        self.hiddenNetwork = hiddenNetwork
    }

    public func validate() throws {
        if networkMode != .off {
            let trimmed = ssid.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.count > 32 {
                throw UserFacingError.invalidInput(field: "Wireless Network Name", reason: "Enter a network name between 1 and 32 characters.")
            }
            if securityMode == .wpa2Personal || securityMode == .wpaWpa2Personal {
                if let pw = passphrase, !pw.isEmpty && (pw.unsafeRawValue.count < 8 || pw.unsafeRawValue.count > 63) {
                    throw UserFacingError.invalidInput(field: "Wireless Password", reason: "WPA2 passwords must be between 8 and 63 characters.")
                }
            }
        }
    }
}

public struct NetworkConfiguration: Sendable, Equatable {
    public var routerMode: RouterMode
    public var dhcpRangeStart: String
    public var dhcpRangeEnd: String
    public var dhcpLeaseMinutes: Int
    public var dhcpReservations: [DHCPReservation]
    public var portMappings: [PortMappingRule]
    public var accessControlEntries: [AccessControlEntry]
    public var natPMPEnabled: Bool
    public var igmpSnoopingEnabled: Bool

    public init(
        routerMode: RouterMode = .bridgeMode,
        dhcpRangeStart: String = "10.0.1.2",
        dhcpRangeEnd: String = "10.0.1.200",
        dhcpLeaseMinutes: Int = 1440,
        dhcpReservations: [DHCPReservation] = [],
        portMappings: [PortMappingRule] = [],
        accessControlEntries: [AccessControlEntry] = [],
        natPMPEnabled: Bool = true,
        igmpSnoopingEnabled: Bool = true
    ) {
        self.routerMode = routerMode
        self.dhcpRangeStart = dhcpRangeStart
        self.dhcpRangeEnd = dhcpRangeEnd
        self.dhcpLeaseMinutes = dhcpLeaseMinutes
        self.dhcpReservations = dhcpReservations
        self.portMappings = portMappings
        self.accessControlEntries = accessControlEntries
        self.natPMPEnabled = natPMPEnabled
        self.igmpSnoopingEnabled = igmpSnoopingEnabled
    }

    public func validate() throws {
        if routerMode != .bridgeMode {
            guard IPAddressValidator.isValidIPv4(dhcpRangeStart), IPAddressValidator.isValidIPv4(dhcpRangeEnd) else {
                throw UserFacingError.invalidInput(field: "DHCP Range", reason: "Enter valid IPv4 start and end addresses.")
            }
        }
    }
}

public struct CoreConfigurationSnapshot: Sendable, Equatable {
    public var baseStation: BaseStationConfiguration
    public var internet: InternetConfiguration
    public var wireless: WirelessConfiguration
    public var network: NetworkConfiguration

    public init(
        baseStation: BaseStationConfiguration = BaseStationConfiguration(),
        internet: InternetConfiguration = InternetConfiguration(),
        wireless: WirelessConfiguration = WirelessConfiguration(),
        network: NetworkConfiguration = NetworkConfiguration()
    ) {
        self.baseStation = baseStation
        self.internet = internet
        self.wireless = wireless
        self.network = network
    }

    public func validate() throws {
        try baseStation.validate()
        try internet.validate()
        try wireless.validate()
        try network.validate()
    }
}

public enum IPAddressValidator {
    public static func isValidIPv4(_ value: String) -> Bool {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        for part in parts {
            guard !part.isEmpty, part.allSatisfy(\.isNumber), let num = Int(part), (0...255).contains(num) else {
                return false
            }
        }
        return true
    }
}
