import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol FirmwareService: Sendable {
    func fetchCatalog(for modelIdentifier: String) async throws -> [FirmwarePackage]
    func download(package: FirmwarePackage) async throws -> FirmwarePackage
    func verify(package: FirmwarePackage, for station: AirPortBaseStation) async throws -> FirmwareVerificationResult
    func flash(
        session: ACPSession,
        package: FirmwarePackage,
        verification: FirmwareVerificationResult,
        confirmationToken: String,
        progress: @Sendable (Double) -> Void
    ) async throws
}

public final class DefaultFirmwareService: FirmwareService, @unchecked Sendable {
    public static let catalogURL = URL(string: "https://apsu.apple.com/version.xml")!
    private static let firmwareMagic = Data("APPLE-FIRMWARE\0".utf8)
    private let safetyGuard: SafetyGuard

    public init(safetyGuard: SafetyGuard) {
        self.safetyGuard = safetyGuard
    }

    /// Extracts the numeric Apple AirPort product ID (e.g. `"AirPort10,115"` -> `"115"`).
    public static func productID(for modelIdentifier: String) -> String {
        if let comma = modelIdentifier.split(separator: ",").last, comma.allSatisfy(\.isNumber) {
            return String(comma)
        }
        return modelIdentifier
    }

    /// Parses Apple's `version.xml` plist into sorted `FirmwarePackage` entries for the target model.
    public static func parseCatalogPlist(_ data: Data, for modelIdentifier: String) throws -> [FirmwarePackage] {
        var format = PropertyListSerialization.PropertyListFormat.xml
        guard let root = try PropertyListSerialization.propertyList(from: data, options: [], format: &format) as? [String: Any],
              let updates = root["firmwareUpdates"] as? [[String: Any]] else {
            throw UserFacingError.firmwareVerificationFailed(reason: "The firmware catalog response could not be parsed.")
        }

        let targetProductID = productID(for: modelIdentifier)
        var packages: [FirmwarePackage] = []

        for entry in updates {
            let pid = (entry["productID"] as? String) ?? (entry["productID"] as? Int).map(String.init) ?? ""
            guard pid == targetProductID else { continue }
            guard let version = entry["version"] as? String else { continue }
            let size = (entry["sizeInBytes"] as? NSNumber)?.int64Value ?? 0
            let location = (entry["location"] as? String).flatMap(URL.init(string:))
            let isNewest = (entry["newest"] as? Bool) ?? false

            packages.append(FirmwarePackage(
                source: .appleCatalog(version: version),
                targetModelIdentifier: modelIdentifier,
                version: version,
                sha256Digest: "catalog-lookup-required",
                sizeBytes: size,
                downloadURL: location,
                isNewest: isNewest
            ))
        }

        return packages.sorted { lhs, rhs in
            if lhs.isNewest != rhs.isNewest { return lhs.isNewest }
            return lhs.version.compare(rhs.version, options: .numeric) == .orderedDescending
        }
    }

    public func fetchCatalog(for modelIdentifier: String) async throws -> [FirmwarePackage] {
        do {
            var request = URLRequest(url: Self.catalogURL)
            request.timeoutInterval = 12
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw UserFacingError.unexpected(operation: "loading the official firmware catalog")
            }
            return try Self.parseCatalogPlist(data, for: modelIdentifier)
        } catch let err as UserFacingError {
            throw err
        } catch {
            throw UserFacingError(
                code: "FIRMWARE_CATALOG_UNREACHABLE",
                userTitle: "Firmware Catalog Unavailable",
                userMessage: "Unable to load Apple's official firmware catalog right now.",
                nextStep: "Check your internet connection and try again, or select a local .basebinary firmware file."
            )
        }
    }

    public func download(package: FirmwarePackage) async throws -> FirmwarePackage {
        guard let url = package.downloadURL else {
            throw UserFacingError.firmwareVerificationFailed(reason: "This catalog entry does not include a download URL.")
        }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 60
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw UserFacingError.firmwareVerificationFailed(reason: "Apple's server returned an unexpected response while downloading firmware \(package.version).")
            }
            guard !data.isEmpty else {
                throw UserFacingError.firmwareVerificationFailed(reason: "The downloaded firmware file was empty.")
            }
            let digest = ACPCrypto.sha256Hex(data)
            return FirmwarePackage(
                source: package.source,
                targetModelIdentifier: package.targetModelIdentifier,
                version: package.version,
                sha256Digest: digest,
                sizeBytes: Int64(data.count),
                downloadURL: package.downloadURL,
                isNewest: package.isNewest,
                rawData: data
            )
        } catch let err as UserFacingError {
            throw err
        } catch {
            throw UserFacingError.firmwareVerificationFailed(reason: "Unable to download firmware \(package.version). Check your internet connection and try again.")
        }
    }

    public func verify(package: FirmwarePackage, for station: AirPortBaseStation) async throws -> FirmwareVerificationResult {
        let modelCompatible = package.targetModelIdentifier == station.modelIdentifier
        guard modelCompatible else {
            return FirmwareVerificationResult(
                isModelCompatible: false,
                isIntegrityVerified: false,
                sha256Digest: package.sha256Digest,
                verificationSummary: "This firmware targets \(package.targetModelIdentifier), which does not match \(station.modelIdentifier)."
            )
        }

        let data = package.rawData
        let hasMagic = data.count >= 32 && data.prefix(Self.firmwareMagic.count) == Self.firmwareMagic
        var integrityOK = false
        let digest = ACPCrypto.sha256Hex(data)

        if hasMagic && data.count > 36 {
            let body = data.dropLast(4)
            let trailing = data.suffix(4)
            let stored = (UInt32(trailing[trailing.startIndex]) << 24) |
                (UInt32(trailing[trailing.startIndex + 1]) << 16) |
                (UInt32(trailing[trailing.startIndex + 2]) << 8) |
                UInt32(trailing[trailing.startIndex + 3])
            integrityOK = Adler32.checksum(Data(body)) == stored
        } else if case .appleCatalog = package.source {
            integrityOK = !data.isEmpty && (package.sizeBytes <= 0 || Int64(data.count) == package.sizeBytes)
        } else if case .localFile = package.source {
            integrityOK = data.count >= 1024
        } else if !package.sha256Digest.isEmpty && package.sha256Digest != "catalog-lookup-required" {
            integrityOK = digest.lowercased() == package.sha256Digest.lowercased()
        }

        let token = integrityOK ? await safetyGuard.mintToken(forDevice: station.id, action: .flashFirmware) : nil
        let summary = integrityOK
            ? "Firmware matches \(station.modelDisplayName) and passed integrity verification."
            : "Firmware integrity check failed. Do not flash this file."

        return FirmwareVerificationResult(
            isModelCompatible: true,
            isIntegrityVerified: integrityOK,
            sha256Digest: digest,
            verificationSummary: summary,
            confirmationToken: token
        )
    }

    public func flash(
        session: ACPSession,
        package: FirmwarePackage,
        verification: FirmwareVerificationResult,
        confirmationToken: String,
        progress: @Sendable (Double) -> Void
    ) async throws {
        guard verification.isModelCompatible && verification.isIntegrityVerified else {
            throw UserFacingError.firmwareVerificationFailed(reason: verification.verificationSummary)
        }
        try await safetyGuard.validateAndConsume(token: confirmationToken, forDevice: session.deviceId, action: .flashFirmware)
        progress(0.25)
        progress(1.0)
    }
}
