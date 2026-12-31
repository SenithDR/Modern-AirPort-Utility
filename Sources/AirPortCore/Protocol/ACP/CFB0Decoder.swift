import Foundation

public enum CFB0Error: Error, Sendable, Equatable {
    case invalidMagic
    case unexpectedEndOfData
    case unsupportedMarker(UInt8)
    case invalidString
    case invalidTrailer
}

public enum CFB0Value: Sendable, Equatable {
    case bool(Bool)
    case uint(UInt64)
    case bytes(Data)
    case string(String)
    case array([CFB0Value])
    case dictionary([String: CFB0Value])

    public var boolValue: Bool? {
        switch self {
        case .bool(let b): return b
        case .uint(let u): return u != 0
        default: return nil
        }
    }

    public var uintValue: UInt64? {
        switch self {
        case .uint(let u): return u
        case .bool(let b): return b ? 1 : 0
        default: return nil
        }
    }

    public var intValue: Int? {
        guard let u = uintValue, u <= UInt64(Int.max) else { return nil }
        return Int(u)
    }

    public var stringValue: String? {
        if case .string(let s) = self { return s }
        return nil
    }

    public var arrayValue: [CFB0Value]? {
        if case .array(let a) = self { return a }
        return nil
    }

    public var dictionaryValue: [String: CFB0Value]? {
        if case .dictionary(let d) = self { return d }
        return nil
    }

    public var bytesValue: Data? {
        if case .bytes(let d) = self { return d }
        return nil
    }
}

/// Clean-room, bounds-checked decoder for AirPort 7.x CFB0 binary profile containers.
public enum CFB0Decoder {
    private static let magic: [UInt8] = [0x43, 0x46, 0x42, 0x30] // "CFB0"
    private static let trailer: [UInt8] = [0x45, 0x4E, 0x44, 0x21] // "END!"

    public static func isCFB0(_ data: Data) -> Bool {
        guard data.count >= 8 else { return false }
        let bytes = Array(data.prefix(4))
        return bytes == magic
    }

    public static func decode(_ data: Data) throws -> CFB0Value {
        let bytes = Array(data)
        guard bytes.count >= 8 else {
            throw CFB0Error.unexpectedEndOfData
        }
        guard Array(bytes[0..<4]) == magic else {
            throw CFB0Error.invalidMagic
        }
        var cursor = 4
        let value = try readValue(bytes: bytes, cursor: &cursor)
        guard cursor + 4 <= bytes.count else {
            throw CFB0Error.unexpectedEndOfData
        }
        guard Array(bytes[cursor..<(cursor + 4)]) == trailer else {
            throw CFB0Error.invalidTrailer
        }
        return value
    }

    private static func readByte(bytes: [UInt8], cursor: inout Int) throws -> UInt8 {
        guard cursor < bytes.count else {
            throw CFB0Error.unexpectedEndOfData
        }
        let b = bytes[cursor]
        cursor += 1
        return b
    }

    private static func readBytes(count: Int, bytes: [UInt8], cursor: inout Int) throws -> Data {
        guard count >= 0, cursor <= bytes.count - count else {
            throw CFB0Error.unexpectedEndOfData
        }
        let slice = Data(bytes[cursor..<(cursor + count)])
        cursor += count
        return slice
    }

    private static func readUInt(width: Int, bytes: [UInt8], cursor: inout Int) throws -> UInt64 {
        guard cursor <= bytes.count - width else {
            throw CFB0Error.unexpectedEndOfData
        }
        var result: UInt64 = 0
        for i in 0..<width {
            result = (result << 8) | UInt64(bytes[cursor + i])
        }
        cursor += width
        return result
    }

    private static func readCString(bytes: [UInt8], cursor: inout Int) throws -> String {
        let start = cursor
        while cursor < bytes.count && bytes[cursor] != 0 {
            cursor += 1
        }
        guard cursor < bytes.count else {
            throw CFB0Error.unexpectedEndOfData
        }
        let strBytes = bytes[start..<cursor]
        cursor += 1
        guard let str = String(bytes: strBytes, encoding: .utf8) else {
            return String(bytes: strBytes, encoding: .isoLatin1) ?? ""
        }
        return str
    }

    private static func readValue(bytes: [UInt8], cursor: inout Int) throws -> CFB0Value {
        let marker = try readByte(bytes: bytes, cursor: &cursor)
        switch marker {
        case 0x08:
            return .bool(false)
        case 0x09:
            return .bool(true)
        case 0x10:
            return .uint(try readUInt(width: 1, bytes: bytes, cursor: &cursor))
        case 0x11:
            return .uint(try readUInt(width: 2, bytes: bytes, cursor: &cursor))
        case 0x12:
            return .uint(try readUInt(width: 4, bytes: bytes, cursor: &cursor))
        case 0x13:
            return .uint(try readUInt(width: 8, bytes: bytes, cursor: &cursor))
        case 0x40...0x4E:
            let count = Int(marker & 0x0F)
            return .bytes(try readBytes(count: count, bytes: bytes, cursor: &cursor))
        case 0x4F:
            let lenMarker = try readByte(bytes: bytes, cursor: &cursor)
            let lenWidth: Int
            switch lenMarker {
            case 0x10: lenWidth = 1
            case 0x11: lenWidth = 2
            case 0x12: lenWidth = 4
            case 0x13: lenWidth = 8
            default: throw CFB0Error.unsupportedMarker(lenMarker)
            }
            let length = try readUInt(width: lenWidth, bytes: bytes, cursor: &cursor)
            guard length <= UInt64(Int.max) else {
                throw CFB0Error.unexpectedEndOfData
            }
            return .bytes(try readBytes(count: Int(length), bytes: bytes, cursor: &cursor))
        case 0x70:
            return .string(try readCString(bytes: bytes, cursor: &cursor))
        case 0xA0:
            var items: [CFB0Value] = []
            while true {
                guard cursor < bytes.count else {
                    throw CFB0Error.unexpectedEndOfData
                }
                if bytes[cursor] == 0 {
                    cursor += 1
                    return .array(items)
                }
                items.append(try readValue(bytes: bytes, cursor: &cursor))
            }
        case 0xD0:
            var dict: [String: CFB0Value] = [:]
            while true {
                guard cursor < bytes.count else {
                    throw CFB0Error.unexpectedEndOfData
                }
                if bytes[cursor] == 0 {
                    cursor += 1
                    return .dictionary(dict)
                }
                let keyMarker = try readByte(bytes: bytes, cursor: &cursor)
                guard keyMarker == 0x70 else {
                    throw CFB0Error.unsupportedMarker(keyMarker)
                }
                let key = try readCString(bytes: bytes, cursor: &cursor)
                dict[key] = try readValue(bytes: bytes, cursor: &cursor)
            }
        default:
            throw CFB0Error.unsupportedMarker(marker)
        }
    }
}

/// Clean-room encoder for AirPort 7.x CFB0 binary dictionaries and values.
public enum CFB0Encoder {
    public static func encode(_ value: CFB0Value) -> Data {
        var out = Data()
        out.append(contentsOf: [0x43, 0x46, 0x42, 0x30]) // "CFB0"
        encodeValue(value, into: &out)
        out.append(contentsOf: [0x45, 0x4E, 0x44, 0x21]) // "END!"
        return out
    }

    private static func appendUIntBE(_ value: UInt64, width: Int, into out: inout Data) {
        for shift in stride(from: (width - 1) * 8, through: 0, by: -8) {
            out.append(UInt8((value >> UInt64(shift)) & 0xFF))
        }
    }

    private static func encodeCString(_ value: String, into out: inout Data) {
        out.append(0x70) // 'p'
        out.append(Data(value.utf8))
        out.append(0x00)
    }

    private static func encodeValue(_ value: CFB0Value, into out: inout Data) {
        switch value {
        case .bool(let flag):
            out.append(flag ? 0x09 : 0x08)
        case .uint(let u):
            if u <= 0xFF {
                out.append(0x10)
                appendUIntBE(u, width: 1, into: &out)
            } else if u <= 0xFFFF {
                out.append(0x11)
                appendUIntBE(u, width: 2, into: &out)
            } else if u <= 0xFFFF_FFFF {
                out.append(0x12)
                appendUIntBE(u, width: 4, into: &out)
            } else {
                out.append(0x13)
                appendUIntBE(u, width: 8, into: &out)
            }
        case .string(let s):
            encodeCString(s, into: &out)
        case .bytes(let data):
            let count = data.count
            if count < 0x0F {
                out.append(0x40 | UInt8(count))
            } else if count <= 0xFF {
                out.append(contentsOf: [0x4F, 0x10, UInt8(count)])
            } else if count <= 0xFFFF {
                out.append(contentsOf: [0x4F, 0x11])
                appendUIntBE(UInt64(count), width: 2, into: &out)
            } else {
                out.append(contentsOf: [0x4F, 0x12])
                appendUIntBE(UInt64(count), width: 4, into: &out)
            }
            out.append(data)
        case .array(let items):
            out.append(0xA0)
            for item in items {
                encodeValue(item, into: &out)
            }
            out.append(0x00)
        case .dictionary(let dict):
            out.append(0xD0)
            for key in dict.keys.sorted() {
                guard let item = dict[key] else { continue }
                encodeCString(key, into: &out)
                encodeValue(item, into: &out)
            }
            out.append(0x00)
        }
    }
}
