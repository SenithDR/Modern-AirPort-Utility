import Foundation

#if canImport(Network)
import Network
#endif

/// Evaluates whether a discovered AirPort model and firmware belong to the supported 7.x family.
public enum HardwareSupportEvaluator {
    public static func isSupported(modelIdentifier: String, firmwareVersion: String) -> Bool {
        guard let major = firmwareVersion.split(separator: ".").first, let majorNum = Int(major) else {
            return false
        }
        return majorNum >= 7
    }

    public static func validateSupport(modelIdentifier: String, firmwareVersion: String) throws {
        if !isSupported(modelIdentifier: modelIdentifier, firmwareVersion: firmwareVersion) {
            throw UserFacingError.unsupportedLegacyModel(model: modelIdentifier, firmware: firmwareVersion)
        }
    }
}

public struct ACPSession: Sendable, Equatable {
    public let deviceId: String
    public let host: String
    public let port: UInt16
    public let modelIdentifier: String
    public let firmwareVersion: String
    public let macAddress: String?
    public let headerKey: Data
    public let password: SecretValue?
    public let openedAt: Date

    public init(
        deviceId: String,
        host: String,
        port: UInt16 = ACPPacket.defaultPort,
        modelIdentifier: String,
        firmwareVersion: String,
        macAddress: String? = nil,
        headerKey: Data,
        password: SecretValue? = nil,
        openedAt: Date = Date()
    ) {
        self.deviceId = deviceId
        self.host = host
        self.port = port
        self.modelIdentifier = modelIdentifier
        self.firmwareVersion = firmwareVersion
        self.macAddress = macAddress
        self.headerKey = headerKey
        self.password = password
        self.openedAt = openedAt
    }
}

public protocol ACPClient: Sendable {
    func connect(host: String, port: UInt16, deviceId: String, modelIdentifier: String, firmwareVersion: String, password: SecretValue) async throws -> ACPSession
    func readProperties(session: ACPSession) async throws -> [String: ACPPropertyValue]
    func writeProperties(session: ACPSession, updates: [String: ACPPropertyValue], confirmationToken: String) async throws
    func restart(session: ACPSession, confirmationToken: String) async throws
    func restoreDefaults(session: ACPSession, confirmationToken: String) async throws
    func readDeviceLogs(session: ACPSession) async throws -> [String]
}

/// Real AirPort 7.x ACP client over TCP port 5009 using public Network.framework APIs.
public final class TCPACPClient: ACPClient, @unchecked Sendable {
    private let safetyGuard: SafetyGuard
    private let errorLogStore: ErrorLogStore
    private let timeoutSeconds: TimeInterval

    public init(
        safetyGuard: SafetyGuard,
        errorLogStore: ErrorLogStore,
        timeoutSeconds: TimeInterval = 10.0
    ) {
        self.safetyGuard = safetyGuard
        self.errorLogStore = errorLogStore
        self.timeoutSeconds = timeoutSeconds
    }

    public func connect(
        host: String,
        port: UInt16 = ACPPacket.defaultPort,
        deviceId: String,
        modelIdentifier: String,
        firmwareVersion: String,
        password: SecretValue
    ) async throws -> ACPSession {
        let headerKey = ACPCrypto.makeHeaderKey(password: password)
        let probeKeys = [ACPPropertyKey.baseStationName, ACPPropertyKey.modelCode, ACPPropertyKey.firmwareVersion, ACPPropertyKey.wanMAC]
        let body = ACPWireElement.encodeGetPropRequest(names: probeKeys)
        let packet = ACPPacket(flags: 4, command: .getProperty, headerKey: headerKey, body: body)

        do {
            let (errorCode, elements) = try await sendACPStream(packet, to: host, port: port)
            if errorCode == ACPPacket.errWrongPassword {
                let err = UserFacingError.invalidPassword()
                await errorLogStore.recordError(
                    operation: "acp.connect",
                    deviceIdentifier: deviceId,
                    error: err,
                    diagnosticDetail: "ACP getprop auth failed with 0xFFFFFFF0 at \(host):\(port)"
                )
                throw err
            }
            if errorCode != 0 {
                let err = UserFacingError.unexpected(operation: "connecting to the base station")
                await errorLogStore.recordError(
                    operation: "acp.connect",
                    deviceIdentifier: deviceId,
                    error: err,
                    diagnosticDetail: String(format: "ACP reply errorCode 0x%08X from %@:%d", errorCode, host, port)
                )
                throw err
            }

            var resolvedModel = modelIdentifier
            var resolvedFirmware = firmwareVersion
            var resolvedMAC: String?

            for el in elements where (el.flags & 1) == 0 {
                let decoded = ACPPropertyValue.fromWireBytes(el.data, forKey: el.name)
                switch el.name {
                case ACPPropertyKey.modelCode:
                    if case let .uint32(code) = decoded {
                        resolvedModel = "AirPort10,\(code)"
                    }
                case ACPPropertyKey.firmwareVersion:
                    if case let .string(fw) = decoded, !fw.isEmpty {
                        resolvedFirmware = fw
                    }
                case ACPPropertyKey.wanMAC:
                    if case let .string(mac) = decoded {
                        resolvedMAC = mac
                    }
                default:
                    break
                }
            }

            try HardwareSupportEvaluator.validateSupport(modelIdentifier: resolvedModel, firmwareVersion: resolvedFirmware)

            return ACPSession(
                deviceId: resolvedMAC ?? deviceId,
                host: host,
                port: port,
                modelIdentifier: resolvedModel,
                firmwareVersion: resolvedFirmware,
                macAddress: resolvedMAC,
                headerKey: headerKey,
                password: password
            )
        } catch let userError as UserFacingError {
            throw userError
        } catch {
            let err = UserFacingError.deviceUnreachable(host: host)
            await errorLogStore.recordError(
                operation: "acp.connect",
                deviceIdentifier: deviceId,
                error: err,
                diagnosticDetail: "Transport failure connecting to \(host):\(port): \(String(describing: error))"
            )
            throw err
        }
    }

    public func readProperties(session: ACPSession) async throws -> [String: ACPPropertyValue] {
        let body = ACPWireElement.encodeGetPropRequest(names: ACPPropertyKey.standardReadKeys)
        let packet = ACPPacket(flags: 4, command: .getProperty, headerKey: session.headerKey, body: body)
        let (errorCode, elements) = try await sendACPStream(packet, to: session.host, port: session.port)
        if errorCode == ACPPacket.errWrongPassword {
            throw UserFacingError.invalidPassword()
        }
        var props: [String: ACPPropertyValue] = [:]
        for el in elements where (el.flags & 1) == 0 {
            props[el.name] = ACPPropertyValue.fromWireBytes(el.data, forKey: el.name)
        }
        return Self.normalize7xProperties(props)
    }

    /// Normalizes AirPort 7.x direct wire properties and decoded `Prof` (CFB0) fields
    /// into canonical `ACPPropertyKey` entries consumed by configuration services.
    public static func normalize7xProperties(_ raw: [String: ACPPropertyValue]) -> [String: ACPPropertyValue] {
        var out = raw

        if case let .data(profData) = raw[ACPPropertyKey.profileBlob],
           let decoded = try? CFB0Decoder.decode(profData),
           let rootDict = decoded.dictionaryValue,
           let restore = rootDict["restoreProfile"]?.dictionaryValue {
            if out[ACPPropertyKey.airPlayEnabled] == nil,
               let enabled = restore["auRR"]?.boolValue {
                out[ACPPropertyKey.airPlayEnabled] = .bool(enabled)
            }
            if out[ACPPropertyKey.airPlaySpeakerName] == nil,
               let speaker = restore["auNN"]?.stringValue, !speaker.isEmpty {
                out[ACPPropertyKey.airPlaySpeakerName] = .string(speaker)
            }
            if out[ACPPropertyKey.airPlayPassword] == nil,
               let pw = restore["auNP"]?.stringValue {
                out[ACPPropertyKey.airPlayPassword] = .string(pw)
            }
            if out[ACPPropertyKey.airPlayOverWAN] == nil,
               let overWAN = restore["aWan"]?.boolValue {
                out[ACPPropertyKey.airPlayOverWAN] = .bool(overWAN)
            }
            if out[ACPPropertyKey.homeKitManaged] == nil,
               let hk = restore["auHE"]?.boolValue {
                out[ACPPropertyKey.homeKitManaged] = .bool(hk)
            }
            if out[ACPPropertyKey.allowSetupOverWAN] == nil,
               let wanSetup = restore["raWB"]?.boolValue {
                out[ACPPropertyKey.allowSetupOverWAN] = .bool(wanSetup)
            }
            if out[ACPPropertyKey.ntpServer] == nil,
               let ntp = restore["ntSV"]?.stringValue, !ntp.isEmpty {
                out[ACPPropertyKey.ntpServer] = .string(ntp)
            }
            if out[ACPPropertyKey.timeZone] == nil,
               let zoneName = restore["timz"]?.dictionaryValue?["zoneName"]?.stringValue, !zoneName.isEmpty {
                out[ACPPropertyKey.timeZone] = .string(zoneName)
            }
            if out[ACPPropertyKey.ipv6Mode] == nil {
                let cfg = restore["6cfg"]?.uintValue
                let auto = restore["6aut"]?.boolValue
                if cfg == 0 {
                    out[ACPPropertyKey.ipv6Mode] = .string(IPv6Mode.linkLocalOnly.rawValue)
                } else if auto == true {
                    out[ACPPropertyKey.ipv6Mode] = .string(IPv6Mode.automatically.rawValue)
                } else if auto == false {
                    out[ACPPropertyKey.ipv6Mode] = .string(IPv6Mode.manually.rawValue)
                }
            }
            if out[ACPPropertyKey.routerMode] == nil {
                if let bsRM = restore["bsRM"]?.uintValue {
                    switch bsRM {
                    case 0: out[ACPPropertyKey.routerMode] = .uint32(RouterMode.dhcpAndNAT.rawValue)
                    case 1: out[ACPPropertyKey.routerMode] = .uint32(RouterMode.dhcpOnly.rawValue)
                    case 3: out[ACPPropertyKey.routerMode] = .uint32(RouterMode.bridgeMode.rawValue)
                    default: break
                    }
                } else if let raNA = restore["raNA"]?.boolValue, let raDS = restore["raDS"]?.boolValue {
                    if raNA {
                        out[ACPPropertyKey.routerMode] = .uint32(RouterMode.dhcpAndNAT.rawValue)
                    } else if raDS {
                        out[ACPPropertyKey.routerMode] = .uint32(RouterMode.dhcpOnly.rawValue)
                    } else {
                        out[ACPPropertyKey.routerMode] = .uint32(RouterMode.bridgeMode.rawValue)
                    }
                } else if let raTr = restore["raTr"]?.uintValue {
                    if raTr == 0 {
                        out[ACPPropertyKey.routerMode] = .uint32(RouterMode.dhcpAndNAT.rawValue)
                    } else if raTr == 0xFFFF_FFFF {
                        out[ACPPropertyKey.routerMode] = .uint32(RouterMode.bridgeMode.rawValue)
                    }
                }
            }

            if let wifi = restore["WiFi"]?.dictionaryValue,
               let radios = wifi["radios"]?.arrayValue,
               let primary = radios.first?.dictionaryValue {
                if out[ACPPropertyKey.wirelessMode] == nil,
                   let raSt = primary["raSt"]?.uintValue {
                    switch raSt {
                    case 3: out[ACPPropertyKey.wirelessMode] = .uint32(WirelessNetworkMode.off.rawValue)
                    case 0: out[ACPPropertyKey.wirelessMode] = .uint32(WirelessNetworkMode.create.rawValue)
                    case 1: out[ACPPropertyKey.wirelessMode] = .uint32(WirelessNetworkMode.joinClient.rawValue)
                    case 20: out[ACPPropertyKey.wirelessMode] = .uint32(WirelessNetworkMode.extend.rawValue)
                    default: break
                    }
                }
                if out[ACPPropertyKey.wirelessSSID] == nil,
                   let ssid = primary["raNm"]?.stringValue {
                    out[ACPPropertyKey.wirelessSSID] = .string(ssid)
                }
                if out[ACPPropertyKey.wirelessSecurity] == nil,
                   let wm = primary["raWM"]?.uintValue {
                    switch wm {
                    case 1: out[ACPPropertyKey.wirelessSecurity] = .string(WirelessSecurityMode.none.rawValue)
                    case 4, 5: out[ACPPropertyKey.wirelessSecurity] = .string(WirelessSecurityMode.wpaWpa2Personal.rawValue)
                    case 7: out[ACPPropertyKey.wirelessSecurity] = .string(WirelessSecurityMode.wpa2Personal.rawValue)
                    case 9, 10, 12: out[ACPPropertyKey.wirelessSecurity] = .string(WirelessSecurityMode.wpa2Enterprise.rawValue)
                    default: break
                    }
                }
                if out[ACPPropertyKey.wirelessChannel24] == nil,
                   let ch = primary["raCh"]?.uintValue, ch > 0 && ch < 1000 {
                    out[ACPPropertyKey.wirelessChannel24] = .uint32(UInt32(ch))
                }
                if out[ACPPropertyKey.wirelessHidden] == nil,
                   let hidden = primary["raCl"]?.boolValue {
                    out[ACPPropertyKey.wirelessHidden] = .bool(hidden)
                }
                if out[ACPPropertyKey.wirelessCountry] == nil,
                   let cc = primary["iso_cc"]?.stringValue, !cc.isEmpty {
                    out[ACPPropertyKey.wirelessCountry] = .string(cc)
                }
                if out[ACPPropertyKey.transmitPower] == nil,
                   let tx = primary["raPo"]?.uintValue {
                    out[ACPPropertyKey.transmitPower] = .uint32(UInt32(tx))
                }
                if out[ACPPropertyKey.multicastRate] == nil,
                   let mc = primary["raMu"]?.uintValue {
                    out[ACPPropertyKey.multicastRate] = .uint32(UInt32(mc))
                }
                if out[ACPPropertyKey.interferenceRobustness] == nil,
                   let ro = primary["raRo"]?.boolValue {
                    out[ACPPropertyKey.interferenceRobustness] = .bool(ro)
                }
                if let vaps = primary["vaps"]?.arrayValue,
                   let guest = vaps.first?.dictionaryValue {
                    if out[ACPPropertyKey.wirelessGuestEnabled] == nil,
                       let en = guest["Enabled"]?.boolValue {
                        out[ACPPropertyKey.wirelessGuestEnabled] = .bool(en)
                    }
                    if out[ACPPropertyKey.wirelessGuestSSID] == nil,
                       let nm = guest["raNm"]?.stringValue, !nm.isEmpty {
                        out[ACPPropertyKey.wirelessGuestSSID] = .string(nm)
                    }
                }
                if radios.count > 1,
                   let secondary = radios[1].dictionaryValue,
                   out[ACPPropertyKey.wirelessChannel5] == nil,
                   let ch5 = secondary["raCh"]?.uintValue, ch5 > 0 && ch5 < 1000 {
                    out[ACPPropertyKey.wirelessChannel5] = .uint32(UInt32(ch5))
                }
            }
        }

        // Map flat 7.8.1 internet, network, and advanced tags.
        if out[ACPPropertyKey.internetMode] == nil,
           case let .uint32(waCV) = raw[ACPPropertyKey.wanConfigValue] {
            switch waCV {
            case 0x8300: out[ACPPropertyKey.internetMode] = .string(InternetConnectionMethod.dhcp.rawValue)
            case 0x8400: out[ACPPropertyKey.internetMode] = .string(InternetConnectionMethod.staticIP.rawValue)
            case 0x8900: out[ACPPropertyKey.internetMode] = .string(InternetConnectionMethod.pppoe.rawValue)
            default: break
            }
        }
        if out[ACPPropertyKey.ipv4Address] == nil,
           case let .string(ip) = raw[ACPPropertyKey.wanIPv4Address], !ip.isEmpty, ip != "0.0.0.0" {
            out[ACPPropertyKey.ipv4Address] = .string(ip)
        }
        if out[ACPPropertyKey.subnetMask] == nil,
           case let .string(sm) = raw[ACPPropertyKey.wanSubnetMask], !sm.isEmpty {
            out[ACPPropertyKey.subnetMask] = .string(sm)
        }
        if out[ACPPropertyKey.routerAddress] == nil,
           case let .string(gw) = raw[ACPPropertyKey.wanRouterAddress], !gw.isEmpty, gw != "0.0.0.0" {
            out[ACPPropertyKey.routerAddress] = .string(gw)
        }
        if out[ACPPropertyKey.dnsServers] == nil {
            var dns: [String] = []
            if case let .string(d1) = raw[ACPPropertyKey.wanDNS1], !d1.isEmpty, d1 != "0.0.0.0" { dns.append(d1) }
            if case let .string(d2) = raw[ACPPropertyKey.wanDNS2], !d2.isEmpty, d2 != "0.0.0.0" { dns.append(d2) }
            if !dns.isEmpty {
                out[ACPPropertyKey.dnsServers] = .string(dns.joined(separator: ","))
            }
        }
        if out[ACPPropertyKey.domainName] == nil,
           case let .string(dn) = raw[ACPPropertyKey.wanDomainName], !dn.isEmpty {
            out[ACPPropertyKey.domainName] = .string(dn)
        }
        if out[ACPPropertyKey.routerMode] == nil,
           case let .uint32(bsRM) = raw[ACPPropertyKey.baseStationRouterMode] {
            switch bsRM {
            case 0: out[ACPPropertyKey.routerMode] = .uint32(RouterMode.dhcpAndNAT.rawValue)
            case 1: out[ACPPropertyKey.routerMode] = .uint32(RouterMode.dhcpOnly.rawValue)
            case 3: out[ACPPropertyKey.routerMode] = .uint32(RouterMode.bridgeMode.rawValue)
            default: break
            }
        }
        if out[ACPPropertyKey.dhcpStart] == nil,
           case let .string(s) = raw[ACPPropertyKey.dhcpRangeBegin], !s.isEmpty {
            out[ACPPropertyKey.dhcpStart] = .string(s)
        }
        if out[ACPPropertyKey.dhcpEnd] == nil,
           case let .string(e) = raw[ACPPropertyKey.dhcpRangeEnd], !e.isEmpty {
            out[ACPPropertyKey.dhcpEnd] = .string(e)
        }
        if out[ACPPropertyKey.dhcpLeaseMinutes] == nil,
           case let .uint32(secs) = raw[ACPPropertyKey.dhcpLeaseSeconds], secs > 0 {
            out[ACPPropertyKey.dhcpLeaseMinutes] = .uint32(max(secs / 60, 1))
        }
        if out[ACPPropertyKey.natPMPEnabled] == nil,
           case let .bool(natOn) = raw[ACPPropertyKey.natFlags] {
            out[ACPPropertyKey.natPMPEnabled] = .bool(natOn)
        }
        if case let .uint32(snAF) = raw[ACPPropertyKey.snmpAccessFlags] {
            if out[ACPPropertyKey.snmpEnabled] == nil {
                out[ACPPropertyKey.snmpEnabled] = .bool((snAF & 0x02) == 0)
            }
            if out[ACPPropertyKey.snmpOverWAN] == nil {
                out[ACPPropertyKey.snmpOverWAN] = .bool((snAF & 0x01) == 0)
            }
        }
        if out[ACPPropertyKey.syslogServer] == nil,
           case let .string(sl) = raw[ACPPropertyKey.syslogClientIP], !sl.isEmpty, sl != "0.0.0.0" {
            out[ACPPropertyKey.syslogServer] = .string(sl)
            out[ACPPropertyKey.syslogEnabled] = .bool(true)
        }
        if out[ACPPropertyKey.allowSetupOverWAN] == nil,
           let legacy = raw[ACPPropertyKey.legacyAllowSetupOverWAN] {
            out[ACPPropertyKey.allowSetupOverWAN] = legacy
        }
        if out[ACPPropertyKey.ntpServer] == nil,
           let legacy = raw[ACPPropertyKey.legacyNtpServer] {
            out[ACPPropertyKey.ntpServer] = legacy
        }
        if out[ACPPropertyKey.statusLEDMode] == nil,
           let legacy = raw[ACPPropertyKey.legacyStatusLEDMode] {
            out[ACPPropertyKey.statusLEDMode] = legacy
        }

        return out
    }

    /// Converts canonical `ACPPropertyKey` updates into native AirPort 7.8.1 `drTY` CFB0 values.
    public static func dirtyPlistDictionary(from updates: [String: ACPPropertyValue]) -> [String: CFB0Value] {
        var dirty: [String: CFB0Value] = [:]
        for key in updates.keys.sorted() {
            guard let value = updates[key] else { continue }
            switch (key, value) {
            case (ACPPropertyKey.routerMode, .uint32(let raw)):
                switch raw {
                case RouterMode.dhcpAndNAT.rawValue: dirty[ACPPropertyKey.baseStationRouterMode] = .uint(0)
                case RouterMode.dhcpOnly.rawValue: dirty[ACPPropertyKey.baseStationRouterMode] = .uint(1)
                case RouterMode.bridgeMode.rawValue: dirty[ACPPropertyKey.baseStationRouterMode] = .uint(3)
                default: break
                }
            case (ACPPropertyKey.dhcpStart, .string(let s)):
                dirty[ACPPropertyKey.dhcpRangeBegin] = .string(s)
            case (ACPPropertyKey.dhcpLeaseMinutes, .uint32(let mins)):
                dirty[ACPPropertyKey.dhcpLeaseSeconds] = .uint(UInt64(mins) * 60)
            case (ACPPropertyKey.natPMPEnabled, .bool(let on)):
                dirty[ACPPropertyKey.natFlags] = .uint(on ? 1 : 0)
            case (ACPPropertyKey.internetMode, .string(let mode)):
                switch mode {
                case InternetConnectionMethod.dhcp.rawValue: dirty[ACPPropertyKey.wanConfigValue] = .uint(0x8300)
                case InternetConnectionMethod.staticIP.rawValue: dirty[ACPPropertyKey.wanConfigValue] = .uint(0x8400)
                case InternetConnectionMethod.pppoe.rawValue: dirty[ACPPropertyKey.wanConfigValue] = .uint(0x8900)
                default: break
                }
            case (ACPPropertyKey.ipv4Address, .string(let s)):
                dirty[ACPPropertyKey.wanIPv4Address] = .string(s)
            case (ACPPropertyKey.subnetMask, .string(let s)):
                dirty[ACPPropertyKey.wanSubnetMask] = .string(s)
            case (ACPPropertyKey.routerAddress, .string(let s)):
                dirty[ACPPropertyKey.wanRouterAddress] = .string(s)
            case (ACPPropertyKey.domainName, .string(let s)):
                dirty[ACPPropertyKey.wanDomainName] = .string(s)
            case (ACPPropertyKey.dnsServers, .string(let csv)):
                let servers = csv.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                dirty[ACPPropertyKey.wanDNS1] = .string(servers.count > 0 ? servers[0] : "0.0.0.0")
                dirty[ACPPropertyKey.wanDNS2] = .string(servers.count > 1 ? servers[1] : "0.0.0.0")
            case (ACPPropertyKey.syslogServer, .string(let s)):
                dirty[ACPPropertyKey.syslogClientIP] = .string(s.isEmpty ? "0.0.0.0" : s)
            case (_, .bool(let b)):
                dirty[key] = .bool(b)
            case (_, .uint32(let u)):
                dirty[key] = .uint(UInt64(u))
            case (_, .int32(let i)):
                dirty[key] = .uint(UInt64(bitPattern: Int64(i)))
            case (_, .string(let s)):
                dirty[key] = .string(s)
            case (_, .data(let d)):
                dirty[key] = .bytes(d)
            }
        }
        return dirty
    }

    /// Applies updates via modern SRP-6a encrypted `acpd.parseDirtyPlist` + `acpd.setDirtyPlist` RPCs.
    public func writeProperties(session: ACPSession, updates: [String: ACPPropertyValue], confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .applyConfiguration)
        guard !updates.isEmpty else { return }

        if let password = session.password {
            let dirty = Self.dirtyPlistDictionary(from: updates)
            guard !dirty.isEmpty else { return }
            do {
                try await ACPEncryptedTransport.authenticateAndSendDirtyPlist(
                    host: session.host,
                    port: session.port,
                    password: password,
                    headerKey: session.headerKey,
                    dirtyPlist: dirty,
                    timeoutSeconds: max(timeoutSeconds, 15.0)
                )
                return
            } catch let userError as UserFacingError {
                throw userError
            } catch {
                let err = UserFacingError.unexpected(operation: "saving configuration changes")
                await errorLogStore.recordError(
                    operation: "acp.setDirtyPlist",
                    deviceIdentifier: session.deviceId,
                    error: err,
                    diagnosticDetail: "Encrypted ACP dirty-plist write failed: \(String(describing: error))"
                )
                throw err
            }
        }

        // Legacy fallback when no SRP password is attached to the session.
        for key in updates.keys.sorted() {
            guard let value = updates[key] else { continue }
            let wireElement = ACPWireElement(name: key, flags: 0, data: value.toWireBytes(forKey: key)).encode()
            let packet = ACPPacket(flags: 0, command: .setProperty, headerKey: session.headerKey, body: wireElement)
            let (errorCode, _) = try await sendACPStream(packet, to: session.host, port: session.port)
            if errorCode == ACPPacket.errWrongPassword {
                throw UserFacingError.invalidPassword()
            }
            if errorCode != 0 {
                let err = UserFacingError.unexpected(operation: "saving setting \(key)")
                await errorLogStore.recordError(
                    operation: "acp.setprop",
                    deviceIdentifier: session.deviceId,
                    error: err,
                    diagnosticDetail: String(format: "setprop %@ rejected with 0x%08X", key, errorCode)
                )
                throw err
            }
        }
    }

    public func restart(session: ACPSession, confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .restart)
        let wireElement = ACPWireElement(name: ACPPropertyKey.reboot, flags: 0, data: ACPPropertyValue.uint32(0).toWireBytes()).encode()
        let packet = ACPPacket(flags: 0, command: .setProperty, headerKey: session.headerKey, body: wireElement)
        _ = try? await sendACPStream(packet, to: session.host, port: session.port)
    }

    public func restoreDefaults(session: ACPSession, confirmationToken: String) async throws {
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .restoreDefaults)
        // Factory reset uses dedicated ACP RPC; guarded behind explicit confirmation.
        let packet = ACPPacket(flags: 0, command: .rpc, headerKey: session.headerKey, body: Data())
        _ = try? await sendACPStream(packet, to: session.host, port: session.port)
    }

    public func readDeviceLogs(session: ACPSession) async throws -> [String] {
        let body = ACPWireElement.encodeGetPropRequest(names: ["logS"])
        let packet = ACPPacket(flags: 4, command: .getProperty, headerKey: session.headerKey, body: body)
        let (_, elements) = try await sendACPStream(packet, to: session.host, port: session.port)
        if let first = elements.first, (first.flags & 1) == 0 {
            let text = String(data: first.data, encoding: .utf8) ?? ""
            return text.components(separatedBy: .newlines).filter { !$0.isEmpty }
        }
        return []
    }

    /// Sends an ACP request and reads the 128-byte reply header followed by streamed `!4s2I` elements until `\0\0\0\0` or EOF.
    private func sendACPStream(_ packet: ACPPacket, to host: String, port: UInt16) async throws -> (UInt32, [ACPWireElement]) {
        #if canImport(Network)
        let encoded = packet.encode()
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port) ?? 5009)
        let connection = NWConnection(to: endpoint, using: .tcp)

        return try await withCheckedThrowingContinuation { continuation in
            let queue = DispatchQueue(label: "com.airportexpress.acp")
            final class StreamState: @unchecked Sendable {
                private let lock = NSLock()
                private var done = false
                var buffer = Data()
                var headerParsed = false
                var errorCode: UInt32 = 0
                var expectedBodySize: Int = 0

                func finish(_ block: () -> Void) {
                    lock.lock()
                    defer { lock.unlock() }
                    guard !done else { return }
                    done = true
                    block()
                }
            }
            let state = StreamState()

            queue.asyncAfter(deadline: .now() + timeoutSeconds) {
                state.finish {
                    connection.cancel()
                    continuation.resume(throwing: UserFacingError.connectionTimedOut())
                }
            }

            @Sendable func checkCompleteAndReadMore() {
                if !state.headerParsed && state.buffer.count >= ACPPacket.headerSize {
                    do {
                        let hdr = try ACPPacket.decodeHeader(state.buffer, validateChecksum: false)
                        state.headerParsed = true
                        state.errorCode = hdr.errorCode
                        state.expectedBodySize = hdr.bodySize
                        state.buffer = Data(state.buffer.dropFirst(ACPPacket.headerSize))
                        if hdr.errorCode != 0 {
                            state.finish {
                                connection.cancel()
                                continuation.resume(returning: (hdr.errorCode, []))
                            }
                            return
                        }
                    } catch {
                        state.finish {
                            connection.cancel()
                            continuation.resume(throwing: error)
                        }
                        return
                    }
                }

                if state.headerParsed {
                    var offset = 0
                    var reachedEnd = (state.expectedBodySize > 0 && state.buffer.count >= state.expectedBodySize)
                    while offset + ACPWireElement.headerSize <= state.buffer.count {
                        let nameBytes = Array(state.buffer[offset..<(offset + 4)])
                        let size = Int(
                            (UInt32(state.buffer[offset + 8]) << 24) |
                            (UInt32(state.buffer[offset + 9]) << 16) |
                            (UInt32(state.buffer[offset + 10]) << 8) |
                            UInt32(state.buffer[offset + 11])
                        )
                        if nameBytes == [0, 0, 0, 0] && offset + ACPWireElement.headerSize + size <= state.buffer.count {
                            reachedEnd = true
                            break
                        }
                        offset += ACPWireElement.headerSize + size
                    }
                    if reachedEnd {
                        let elements = ACPWireElement.decodeStream(state.buffer)
                        state.finish {
                            connection.cancel()
                            continuation.resume(returning: (state.errorCode, elements))
                        }
                        return
                    }
                }

                connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, isComplete, recvErr in
                    if let data, !data.isEmpty {
                        state.buffer.append(data)
                    }
                    if isComplete || recvErr != nil {
                        if state.headerParsed {
                            let elements = ACPWireElement.decodeStream(state.buffer)
                            state.finish {
                                connection.cancel()
                                continuation.resume(returning: (state.errorCode, elements))
                            }
                        } else {
                            state.finish {
                                connection.cancel()
                                continuation.resume(throwing: recvErr ?? ACPProtocolError.packetTooShort)
                            }
                        }
                        return
                    }
                    checkCompleteAndReadMore()
                }
            }

            connection.stateUpdateHandler = { connState in
                switch connState {
                case .ready:
                    connection.send(content: encoded, completion: .contentProcessed { sendErr in
                        if let sendErr {
                            state.finish {
                                connection.cancel()
                                continuation.resume(throwing: sendErr)
                            }
                            return
                        }
                        checkCompleteAndReadMore()
                    })
                case .waiting(let err):
                    let msg = String(describing: err)
                    if msg.contains("Policy") || msg.contains("denied") || msg.contains("50") {
                        state.finish {
                            connection.cancel()
                            continuation.resume(throwing: UserFacingError(
                                code: "LOCAL_NETWORK_PERMISSION",
                                userTitle: "Local Network Access Required",
                                userMessage: "macOS blocked this connection to your local network.",
                                nextStep: "Allow Tarmac in System Settings > Privacy & Security > Local Network, then try again."
                            ))
                        }
                    }
                case .failed(let err):
                    state.finish {
                        connection.cancel()
                        continuation.resume(throwing: err)
                    }
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
        #else
        throw UserFacingError.unexpected(operation: "connecting to \(host):\(port) on this platform")
        #endif
    }
}
