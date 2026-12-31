import Foundation

/// Pure Swift Adler-32 checksum used by ACP packet headers and firmware verification.
public enum Adler32 {
    private static let modAdler: UInt32 = 65_521

    public static func checksum(_ data: Data) -> UInt32 {
        var a: UInt32 = 1
        var b: UInt32 = 0
        for byte in data {
            a = (a + UInt32(byte)) % modAdler
            b = (b + a) % modAdler
        }
        return (b << 16) | a
    }
}

/// Clean-room ACP command opcodes used over TCP port 5009.
public enum ACPCommand: UInt32, Sendable, Equatable {
    case flashFirmware = 0x10
    case getProperty = 0x14
    case setProperty = 0x15
    case rpc = 0x19
    case auth = 0x1A
}

public enum ACPProtocolError: Error, Sendable, Equatable {
    case invalidMagic
    case packetTooShort
    case bodyLengthMismatch
    case invalidHeaderChecksum
    case invalidBodyChecksum
    case unsupportedCommand(UInt32)
}

/// 128-byte big-endian `acpp` binary packet framing (`!4s8i12x32s48x`) for AirPort 7.x ACP over TCP 5009.
public struct ACPPacket: Sendable, Equatable {
    public static let magic: [UInt8] = Array("acpp".utf8)
    public static let headerSize: Int = 128
    public static let defaultVersion: UInt32 = 0x0003_0001
    public static let defaultPort: UInt16 = 5009
    public static let errWrongPassword: UInt32 = 0xFFFF_FFF0

    public let version: UInt32
    public let flags: UInt32
    public let unused: UInt32
    public let command: ACPCommand
    public let errorCode: UInt32
    public let headerKey: Data
    public let body: Data

    public init(
        version: UInt32 = Self.defaultVersion,
        flags: UInt32 = 0,
        unused: UInt32 = 0,
        command: ACPCommand,
        errorCode: UInt32 = 0,
        headerKey: Data = Data(count: 32),
        body: Data = Data()
    ) {
        self.version = version
        self.flags = flags
        self.unused = unused
        self.command = command
        self.errorCode = errorCode
        var normalizedKey = Data(count: 32)
        let copyLen = min(headerKey.count, 32)
        if copyLen > 0 {
            normalizedKey.replaceSubrange(0..<copyLen, with: headerKey.prefix(copyLen))
        }
        self.headerKey = normalizedKey
        self.body = body
    }

    /// Encodes the 128-byte header followed by the body.
    public func encode() -> Data {
        var header = Data(count: Self.headerSize)
        header.replaceSubrange(0..<4, with: Self.magic)
        writeUInt32BE(version, to: &header, at: 4)
        // offset 8..11: headerChecksum (zeroed during checksum calculation)
        writeUInt32BE(Adler32.checksum(body), to: &header, at: 12)
        writeUInt32BE(UInt32(body.count), to: &header, at: 16)
        writeUInt32BE(flags, to: &header, at: 20)
        writeUInt32BE(unused, to: &header, at: 24)
        writeUInt32BE(command.rawValue, to: &header, at: 28)
        writeUInt32BE(errorCode, to: &header, at: 32)
        // offset 36..47: 12 zero bytes
        header.replaceSubrange(48..<80, with: headerKey.prefix(32))
        // offset 80..127: 48 zero bytes

        let hdrChecksum = Adler32.checksum(header)
        writeUInt32BE(hdrChecksum, to: &header, at: 8)

        var packet = Data()
        packet.reserveCapacity(Self.headerSize + body.count)
        packet.append(header)
        packet.append(body)
        return packet
    }

    /// Decodes a 128-byte ACP header (without requiring the full body yet, for streamed replies).
    public static func decodeHeader(_ headerData: Data, validateChecksum: Bool = true) throws -> (
        version: UInt32,
        bodyChecksum: UInt32,
        bodySize: Int,
        flags: UInt32,
        unused: UInt32,
        command: ACPCommand,
        errorCode: UInt32,
        headerKey: Data
    ) {
        guard headerData.count >= Self.headerSize else {
            throw ACPProtocolError.packetTooShort
        }
        let headerBytes = Data(headerData.prefix(Self.headerSize))
        guard Array(headerBytes[0..<4]) == Self.magic else {
            throw ACPProtocolError.invalidMagic
        }

        if validateChecksum {
            let storedHeaderChecksum = readUInt32BE(headerBytes, at: 8)
            var zeroedHeader = headerBytes
            zeroedHeader.replaceSubrange(8..<12, with: [0, 0, 0, 0])
            let computedHeaderChecksum = Adler32.checksum(zeroedHeader)
            guard storedHeaderChecksum == computedHeaderChecksum else {
                throw ACPProtocolError.invalidHeaderChecksum
            }
        }

        let version = readUInt32BE(headerBytes, at: 4)
        let bodyChecksum = readUInt32BE(headerBytes, at: 12)
        let bodySize = Int(readUInt32BE(headerBytes, at: 16))
        let flags = readUInt32BE(headerBytes, at: 20)
        let unused = readUInt32BE(headerBytes, at: 24)
        let rawCommand = readUInt32BE(headerBytes, at: 28)
        let errorCode = readUInt32BE(headerBytes, at: 32)
        let key = Data(headerBytes[48..<80])

        guard let command = ACPCommand(rawValue: rawCommand) else {
            throw ACPProtocolError.unsupportedCommand(rawCommand)
        }
        return (version, bodyChecksum, bodySize, flags, unused, command, errorCode, key)
    }

    public static func decode(_ data: Data) throws -> ACPPacket {
        let hdr = try decodeHeader(data, validateChecksum: true)
        guard data.count == Self.headerSize + hdr.bodySize else {
            throw ACPProtocolError.bodyLengthMismatch
        }
        let body = hdr.bodySize > 0 ? Data(data.suffix(hdr.bodySize)) : Data()
        guard Adler32.checksum(body) == hdr.bodyChecksum else {
            throw ACPProtocolError.invalidBodyChecksum
        }
        return ACPPacket(
            version: hdr.version,
            flags: hdr.flags,
            unused: hdr.unused,
            command: hdr.command,
            errorCode: hdr.errorCode,
            headerKey: hdr.headerKey,
            body: body
        )
    }

    private func writeUInt32BE(_ value: UInt32, to data: inout Data, at offset: Int) {
        let be = value.bigEndian
        withUnsafeBytes(of: be) { bytes in
            data.replaceSubrange(offset..<(offset + 4), with: bytes)
        }
    }

    private static func readUInt32BE(_ data: Data, at offset: Int) -> UInt32 {
        let b0 = UInt32(data[offset]) << 24
        let b1 = UInt32(data[offset + 1]) << 16
        let b2 = UInt32(data[offset + 2]) << 8
        let b3 = UInt32(data[offset + 3])
        return b0 | b1 | b2 | b3
    }
}
