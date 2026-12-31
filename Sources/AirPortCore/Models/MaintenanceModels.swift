import Foundation

public struct AuxiliaryHardwareConfiguration: Sendable, Equatable, Codable {
    public var printerSharingEnabled: Bool
    public var printerName: String
    public var wpsEnabled: Bool
    public var diskSharingEnabled: Bool
    public var diskShareSecureMode: String

    public init(
        printerSharingEnabled: Bool = false,
        printerName: String = "",
        wpsEnabled: Bool = false,
        diskSharingEnabled: Bool = false,
        diskShareSecureMode: String = "Base Station Password"
    ) {
        self.printerSharingEnabled = printerSharingEnabled
        self.printerName = printerName
        self.wpsEnabled = wpsEnabled
        self.diskSharingEnabled = diskSharingEnabled
        self.diskShareSecureMode = diskShareSecureMode
    }
}

public enum BackupFormat: String, Sendable, Equatable, Codable, CaseIterable {
    case baseconfig
    case apxconfig

    public var fileExtension: String { rawValue }

    public var displayName: String {
        switch self {
        case .baseconfig: return "Apple AirPort (.baseconfig)"
        case .apxconfig: return "AirPortExpress Native (.apxconfig)"
        }
    }
}

public enum BackupSection: String, Sendable, Equatable, Codable, CaseIterable, Hashable {
    case baseStation
    case airPlay
    case internet
    case wireless
    case network
    case auxiliaryHardware
    case advancedOptions

    public var displayName: String {
        switch self {
        case .baseStation: return "Base Station"
        case .airPlay: return "AirPlay"
        case .internet: return "Internet"
        case .wireless: return "Wireless"
        case .network: return "Network"
        case .auxiliaryHardware: return "Printers and Disks"
        case .advancedOptions: return "Advanced Options"
        }
    }
}

public struct ConfigurationBackup: Sendable, Equatable, Codable {
    public let format: BackupFormat
    public let schemaVersion: String
    public let exportedAt: Date
    public let sourceModelIdentifier: String
    public let sourceFirmwareVersion: String
    public let includesAdvancedOptions: Bool
    public let sections: Set<BackupSection>
    public let payload: Data

    public init(
        format: BackupFormat,
        schemaVersion: String = "1.0",
        exportedAt: Date = Date(),
        sourceModelIdentifier: String,
        sourceFirmwareVersion: String,
        includesAdvancedOptions: Bool,
        sections: Set<BackupSection>,
        payload: Data
    ) {
        self.format = format
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.sourceModelIdentifier = sourceModelIdentifier
        self.sourceFirmwareVersion = sourceFirmwareVersion
        self.includesAdvancedOptions = includesAdvancedOptions
        self.sections = sections
        self.payload = payload
    }
}

public enum FirmwareSource: Sendable, Equatable {
    case localFile(URL)
    case appleCatalog(version: String)
}

public struct FirmwarePackage: Sendable, Equatable, Identifiable {
    public var id: String { "\(targetModelIdentifier)-\(version)" }
    public let source: FirmwareSource
    public let targetModelIdentifier: String
    public let version: String
    public let sha256Digest: String
    public let sizeBytes: Int64
    public let downloadURL: URL?
    public let isNewest: Bool
    public let rawData: Data

    public init(
        source: FirmwareSource,
        targetModelIdentifier: String,
        version: String,
        sha256Digest: String,
        sizeBytes: Int64,
        downloadURL: URL? = nil,
        isNewest: Bool = false,
        rawData: Data = Data()
    ) {
        self.source = source
        self.targetModelIdentifier = targetModelIdentifier
        self.version = version
        self.sha256Digest = sha256Digest
        self.sizeBytes = sizeBytes
        self.downloadURL = downloadURL
        self.isNewest = isNewest
        self.rawData = rawData
    }
}

public struct FirmwareVerificationResult: Sendable, Equatable, Codable {
    public let isModelCompatible: Bool
    public let isIntegrityVerified: Bool
    public let sha256Digest: String
    public let verificationSummary: String
    public let confirmationToken: String?

    public init(
        isModelCompatible: Bool,
        isIntegrityVerified: Bool,
        sha256Digest: String,
        verificationSummary: String,
        confirmationToken: String? = nil
    ) {
        self.isModelCompatible = isModelCompatible
        self.isIntegrityVerified = isIntegrityVerified
        self.sha256Digest = sha256Digest
        self.verificationSummary = verificationSummary
        self.confirmationToken = confirmationToken
    }
}
