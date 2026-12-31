import Foundation

public protocol FirmwareService: Sendable {
    func fetchCatalog(for modelIdentifier: String) async throws -> [FirmwarePackage]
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
    private static let firmwareMagic = Data("APPLE-FIRMWARE\0".utf8)
    private let safetyGuard: SafetyGuard

    public init(safetyGuard: SafetyGuard) {
        self.safetyGuard = safetyGuard
    }

    public func fetchCatalog(for modelIdentifier: String) async throws -> [FirmwarePackage] {
        // Known final official versions for reference when offline or Apple catalog is retired.
        if modelIdentifier == "AirPort10,115" {
            return [
                FirmwarePackage(
                    source: .appleCatalog(version: "7.8.1"),
                    targetModelIdentifier: "AirPort10,115",
                    version: "7.8.1",
                    sha256Digest: "catalog-lookup-required",
                    sizeBytes: 0
                )
            ]
        }
        return []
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
