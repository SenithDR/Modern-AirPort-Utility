import Foundation

#if canImport(Network)
import Network
#endif

public protocol DiscoveryService: Sendable {
    /// Streams live inventory updates for `_airport._tcp`, `_airplay._tcp`, and `_raop._tcp`.
    func discoverBaseStations() -> AsyncStream<[AirPortBaseStation]>

    /// Resolves a specific IP address or hostname ("Configure Other").
    func resolveDirect(host: String, port: UInt16) async throws -> AirPortBaseStation

    /// Performs read-only AirPlay 2 endpoint diagnostics for a device.
    func inspectAirPlayDiagnostics(for station: AirPortBaseStation) async throws -> AirPlayEndpointDiagnostics
}

/// Public Network.framework discovery provider browsing AirPort and AirPlay 2 Bonjour services.
public final class NetworkDiscoveryProvider: DiscoveryService, @unchecked Sendable {
    private let lock = NSLock()
    private var airportEntries: [String: AirPortBaseStation] = [:]
    private var airPlayNamesByMAC: [String: String] = [:]
    private var airPlayMetaByMAC: [String: [String: String]] = [:]
    private var raopIdsByMAC: [String: String] = [:]
    private var activeBrowsers: [Any] = []

    public init() {}

    public func discoverBaseStations() -> AsyncStream<[AirPortBaseStation]> {
        AsyncStream { continuation in
            #if canImport(Network)
            let queue = DispatchQueue(label: "com.airportexpress.discovery")
            let airportBrowser = NWBrowser(for: .bonjourWithTXTRecord(type: "_airport._tcp", domain: "local."), using: .tcp)
            let airPlayBrowser = NWBrowser(for: .bonjourWithTXTRecord(type: "_airplay._tcp", domain: "local."), using: .tcp)
            let raopBrowser = NWBrowser(for: .bonjourWithTXTRecord(type: "_raop._tcp", domain: "local."), using: .tcp)

            let emit: @Sendable () -> Void = { [weak self] in
                guard let self else { return }
                continuation.yield(self.buildMergedStations())
            }

            airportBrowser.browseResultsChangedHandler = { [weak self] results, _ in
                guard let self else { return }
                self.updateAirportResults(results)
                emit()
            }

            airPlayBrowser.browseResultsChangedHandler = { [weak self] results, _ in
                guard let self else { return }
                self.updateAirPlayResults(results)
                emit()
            }

            raopBrowser.browseResultsChangedHandler = { [weak self] results, _ in
                guard let self else { return }
                self.updateRAOPResults(results)
                emit()
            }

            lock.lock()
            activeBrowsers = [airportBrowser, airPlayBrowser, raopBrowser]
            lock.unlock()

            airportBrowser.start(queue: queue)
            airPlayBrowser.start(queue: queue)
            raopBrowser.start(queue: queue)

            continuation.onTermination = { [weak self] _ in
                airportBrowser.cancel()
                airPlayBrowser.cancel()
                raopBrowser.cancel()
                self?.lock.lock()
                self?.activeBrowsers.removeAll()
                self?.lock.unlock()
            }
            #else
            continuation.yield([])
            continuation.finish()
            #endif
        }
    }

    public func resolveDirect(host: String, port: UInt16 = ACPPacket.defaultPort) async throws -> AirPortBaseStation {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw UserFacingError.invalidInput(field: "Address", reason: "Enter an IP address or hostname.")
        }

        // Default profile for direct IP access until authenticated ACP inspection refreshes metadata.
        return AirPortBaseStation(
            id: "direct::\(trimmed)",
            name: trimmed,
            modelIdentifier: "AirPort10,115",
            ipAddress: trimmed,
            hostname: trimmed,
            macAddress: nil,
            firmwareVersion: "7.8.1",
            connectionPath: .unknown
        )
    }

    public func inspectAirPlayDiagnostics(for station: AirPortBaseStation) async throws -> AirPlayEndpointDiagnostics {
        let mac = station.macAddress ?? station.id
        let (meta, speaker, raop): ([String: String], String?, String?) = lock.withLock {
            (airPlayMetaByMAC[mac] ?? [:], airPlayNamesByMAC[mac] ?? station.airPlaySpeakerName, raopIdsByMAC[mac])
        }

        let reachable = speaker != nil || !meta.isEmpty
        let accessSummary: String
        if station.isHomeKitManaged {
            accessSummary = "Managed by Apple Home (HomeKit)"
        } else if let flags = meta["flags"], flags.contains("4") {
            accessSummary = "Open on local network"
        } else {
            accessSummary = reachable ? "Available on local network" : "AirPlay endpoint not currently advertised"
        }

        return AirPlayEndpointDiagnostics(
            advertisedSpeakerName: speaker,
            serviceReachable: reachable,
            protocolVersion: meta["protovers"],
            sourceVersion: meta["srcvers"],
            firmwareBuild: meta["fv"],
            raopIdentifier: raop,
            accessControlSummary: accessSummary
        )
    }

    private func buildMergedStations() -> [AirPortBaseStation] {
        lock.lock()
        defer { lock.unlock() }
        return airportEntries.values.map { station in
            let mac = station.macAddress ?? station.id
            let speaker = airPlayNamesByMAC[mac] ?? station.airPlaySpeakerName
            return AirPortBaseStation(
                id: station.id,
                name: station.name,
                modelIdentifier: station.modelIdentifier,
                ipAddress: station.ipAddress,
                hostname: station.hostname,
                macAddress: station.macAddress,
                firmwareVersion: station.firmwareVersion,
                airPlaySpeakerName: speaker,
                connectionPath: station.connectionPath,
                healthStatus: station.healthStatus,
                warnings: station.warnings,
                isHomeKitManaged: station.isHomeKitManaged,
                lastSeenAt: station.lastSeenAt
            )
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    #if canImport(Network)
    private func updateAirportResults(_ results: Set<NWBrowser.Result>) {
        var next: [String: AirPortBaseStation] = [:]
        for result in results {
            guard case let .service(name, _, _, _) = result.endpoint else { continue }
            var txt: [String: String] = [:]
            if case let .bonjour(record) = result.metadata {
                txt = record.dictionary
            }
            let rawMAC = txt["waMA"] ?? txt["raMA"]
            let mac = rawMAC.flatMap { AirPortBaseStation.normalizeMAC($0) }
            let modelCode = txt["syAP"] ?? "115"
            let modelId = modelCode.hasPrefix("AirPort") ? modelCode : "AirPort10,\(modelCode)"
            let fw = txt["syVs"] ?? "7.8.1"
            let host = "\(name.replacingOccurrences(of: " ", with: "-")).local."

            let station = AirPortBaseStation(
                id: mac ?? host,
                name: name,
                modelIdentifier: modelId,
                ipAddress: host,
                hostname: host,
                macAddress: mac,
                firmwareVersion: fw,
                connectionPath: .unknown
            )
            next[station.id] = station
        }
        lock.lock()
        airportEntries = next
        lock.unlock()
    }

    private func updateAirPlayResults(_ results: Set<NWBrowser.Result>) {
        var names: [String: String] = [:]
        var metas: [String: [String: String]] = [:]
        for result in results {
            guard case let .service(name, _, _, _) = result.endpoint else { continue }
            guard case let .bonjour(record) = result.metadata else { continue }
            let dict = record.dictionary
            guard let model = dict["model"], model.hasPrefix("AirPort"),
                  let devId = dict["deviceid"],
                  let mac = AirPortBaseStation.normalizeMAC(devId) else { continue }
            names[mac] = name
            metas[mac] = dict
        }
        lock.lock()
        airPlayNamesByMAC = names
        airPlayMetaByMAC = metas
        lock.unlock()
    }

    private func updateRAOPResults(_ results: Set<NWBrowser.Result>) {
        var ids: [String: String] = [:]
        for result in results {
            guard case let .service(name, _, _, _) = result.endpoint else { continue }
            let parts = name.split(separator: "@", maxSplits: 1)
            if let macPart = parts.first, let mac = AirPortBaseStation.normalizeMAC(String(macPart)) {
                ids[mac] = name
            }
        }
        lock.lock()
        raopIdsByMAC = ids
        lock.unlock()
    }
    #endif
}
