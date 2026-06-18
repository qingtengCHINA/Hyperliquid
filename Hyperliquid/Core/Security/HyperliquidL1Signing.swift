//
//  HyperliquidL1Signing.swift
//  Hyperliquid
//
//  Byte-level foundation for Hyperliquid L1 action signing: ordered msgpack,
//  Keccak-256 action hash, phantom-agent construction, and EIP-712 digest.
//

import Foundation

nonisolated enum HyperliquidWireValue {
    case null
    case bool(Bool)
    case int(Int64)
    case uint(UInt64)
    case string(String)
    case binary(Data)
    case array([HyperliquidWireValue])
    case map([(String, HyperliquidWireValue)])

    var jsonObject: Any {
        switch self {
        case .null:
            return NSNull()
        case .bool(let value):
            return value
        case .int(let value):
            return value
        case .uint(let value):
            return value
        case .string(let value):
            return value
        case .binary(let value):
            return "0x\(value.hlHexString)"
        case .array(let values):
            return values.map(\.jsonObject)
        case .map(let fields):
            var object: [String: Any] = [:]
            for (key, value) in fields {
                object[key] = value.jsonObject
            }
            return object
        }
    }
}

nonisolated struct HyperliquidPhantomAgent: Equatable {
    let source: String
    let connectionID: Data
}

nonisolated enum HyperliquidL1Signing {
    private static let eip712DomainType = "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
    private static let agentType = "Agent(string source,bytes32 connectionId)"
    private static let domainName = "Exchange"
    private static let domainVersion = "1"
    private static let domainChainID: UInt64 = 1337
    private static let zeroAddress = "0x0000000000000000000000000000000000000000"

    static func actionHash(
        action: HyperliquidWireValue,
        vaultAddress: String?,
        nonce: Int,
        expiresAfter: Int? = nil
    ) throws -> Data {
        var data = try HyperliquidMsgPackEncoder.encode(action)
        data.append(contentsOf: UInt64(nonce).bigEndianBytes)

        if let vaultAddress {
            data.append(0x01)
            data.append(try addressBytes(vaultAddress))
        } else {
            data.append(0x00)
        }

        if let expiresAfter {
            data.append(0x00)
            data.append(contentsOf: UInt64(expiresAfter).bigEndianBytes)
        }

        return Keccak256.hash(data)
    }

    static func phantomAgent(
        action: HyperliquidWireValue,
        vaultAddress: String?,
        nonce: Int,
        expiresAfter: Int? = nil,
        isMainnet: Bool
    ) throws -> HyperliquidPhantomAgent {
        let hash = try actionHash(
            action: action,
            vaultAddress: vaultAddress,
            nonce: nonce,
            expiresAfter: expiresAfter
        )
        return HyperliquidPhantomAgent(source: isMainnet ? "a" : "b", connectionID: hash)
    }

    static func agentTypedDataDigest(_ phantomAgent: HyperliquidPhantomAgent) throws -> Data {
        var data = Data([0x19, 0x01])
        data.append(try agentDomainSeparator())
        data.append(try agentStructHash(phantomAgent))
        return Keccak256.hash(data)
    }

    static func signingDigest(
        action: HyperliquidWireValue,
        vaultAddress: String?,
        nonce: Int,
        expiresAfter: Int? = nil,
        isMainnet: Bool
    ) throws -> Data {
        let agent = try phantomAgent(
            action: action,
            vaultAddress: vaultAddress,
            nonce: nonce,
            expiresAfter: expiresAfter,
            isMainnet: isMainnet
        )
        return try agentTypedDataDigest(agent)
    }

    static func floatToWire(_ value: Double) throws -> String {
        let rounded = String(format: "%.8f", locale: Locale(identifier: "en_US_POSIX"), value)
        guard let roundedValue = Double(rounded), abs(roundedValue - value) < 1e-12 else {
            throw HyperliquidError.signing("Float \(value) cannot be represented safely with 8 decimals.")
        }

        var normalized = rounded
        while normalized.contains(".") && normalized.last == "0" {
            normalized.removeLast()
        }
        if normalized.last == "." {
            normalized.removeLast()
        }
        return normalized == "-0" ? "0" : normalized
    }

    static func keccak256(_ data: Data) -> Data {
        Keccak256.hash(data)
    }

    private static func addressBytes(_ address: String) throws -> Data {
        var hex = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.lowercased().hasPrefix("0x") {
            hex.removeFirst(2)
        }
        guard hex.count == 40 else {
            throw HyperliquidError.signing("Expected a 20-byte 0x address.")
        }
        return try Data(hlHex: hex)
    }

    private static func agentDomainSeparator() throws -> Data {
        var encoded = Data()
        encoded.append(hashString(eip712DomainType))
        encoded.append(hashString(domainName))
        encoded.append(hashString(domainVersion))
        encoded.append(uint256(domainChainID))
        encoded.append(try addressWord(zeroAddress))
        return Keccak256.hash(encoded)
    }

    private static func agentStructHash(_ agent: HyperliquidPhantomAgent) throws -> Data {
        guard agent.connectionID.count == 32 else {
            throw HyperliquidError.signing("Agent connectionId must be bytes32.")
        }

        var encoded = Data()
        encoded.append(hashString(agentType))
        encoded.append(hashString(agent.source))
        encoded.append(agent.connectionID)
        return Keccak256.hash(encoded)
    }

    private static func hashString(_ string: String) -> Data {
        Keccak256.hash(Data(string.utf8))
    }

    private static func uint256(_ value: UInt64) -> Data {
        var data = Data(repeating: 0, count: 24)
        data.append(contentsOf: value.bigEndianBytes)
        return data
    }

    private static func addressWord(_ address: String) throws -> Data {
        let bytes = try addressBytes(address)
        var data = Data(repeating: 0, count: 12)
        data.append(bytes)
        return data
    }
}

nonisolated enum HyperliquidMsgPackEncoder {
    static func encode(_ value: HyperliquidWireValue) throws -> Data {
        var data = Data()
        try append(value, to: &data)
        return data
    }

    private static func append(_ value: HyperliquidWireValue, to data: inout Data) throws {
        switch value {
        case .null:
            data.append(0xc0)
        case .bool(let value):
            data.append(value ? 0xc3 : 0xc2)
        case .int(let value):
            appendInt(value, to: &data)
        case .uint(let value):
            appendUInt(value, to: &data)
        case .string(let value):
            guard let bytes = value.data(using: .utf8) else {
                throw HyperliquidError.signing("Could not UTF-8 encode string.")
            }
            appendStringHeader(byteCount: bytes.count, to: &data)
            data.append(bytes)
        case .binary(let value):
            appendBinaryHeader(byteCount: value.count, to: &data)
            data.append(value)
        case .array(let values):
            appendArrayHeader(count: values.count, to: &data)
            for value in values {
                try append(value, to: &data)
            }
        case .map(let fields):
            appendMapHeader(count: fields.count, to: &data)
            for (key, value) in fields {
                try append(.string(key), to: &data)
                try append(value, to: &data)
            }
        }
    }

    private static func appendInt(_ value: Int64, to data: inout Data) {
        if value >= 0 {
            appendUInt(UInt64(value), to: &data)
        } else if value >= -32 {
            data.append(UInt8(bitPattern: Int8(value)))
        } else if value >= Int64(Int8.min) {
            data.append(0xd0)
            data.append(UInt8(bitPattern: Int8(value)))
        } else if value >= Int64(Int16.min) {
            data.append(0xd1)
            data.append(contentsOf: Int16(value).bigEndianBytes)
        } else if value >= Int64(Int32.min) {
            data.append(0xd2)
            data.append(contentsOf: Int32(value).bigEndianBytes)
        } else {
            data.append(0xd3)
            data.append(contentsOf: value.bigEndianBytes)
        }
    }

    private static func appendUInt(_ value: UInt64, to data: inout Data) {
        if value <= 0x7f {
            data.append(UInt8(value))
        } else if value <= UInt64(UInt8.max) {
            data.append(0xcc)
            data.append(UInt8(value))
        } else if value <= UInt64(UInt16.max) {
            data.append(0xcd)
            data.append(contentsOf: UInt16(value).bigEndianBytes)
        } else if value <= UInt64(UInt32.max) {
            data.append(0xce)
            data.append(contentsOf: UInt32(value).bigEndianBytes)
        } else {
            data.append(0xcf)
            data.append(contentsOf: value.bigEndianBytes)
        }
    }

    private static func appendStringHeader(byteCount: Int, to data: inout Data) {
        if byteCount <= 31 {
            data.append(0xa0 | UInt8(byteCount))
        } else if byteCount <= Int(UInt8.max) {
            data.append(0xd9)
            data.append(UInt8(byteCount))
        } else if byteCount <= Int(UInt16.max) {
            data.append(0xda)
            data.append(contentsOf: UInt16(byteCount).bigEndianBytes)
        } else {
            data.append(0xdb)
            data.append(contentsOf: UInt32(byteCount).bigEndianBytes)
        }
    }

    private static func appendBinaryHeader(byteCount: Int, to data: inout Data) {
        if byteCount <= Int(UInt8.max) {
            data.append(0xc4)
            data.append(UInt8(byteCount))
        } else if byteCount <= Int(UInt16.max) {
            data.append(0xc5)
            data.append(contentsOf: UInt16(byteCount).bigEndianBytes)
        } else {
            data.append(0xc6)
            data.append(contentsOf: UInt32(byteCount).bigEndianBytes)
        }
    }

    private static func appendArrayHeader(count: Int, to data: inout Data) {
        if count <= 15 {
            data.append(0x90 | UInt8(count))
        } else if count <= Int(UInt16.max) {
            data.append(0xdc)
            data.append(contentsOf: UInt16(count).bigEndianBytes)
        } else {
            data.append(0xdd)
            data.append(contentsOf: UInt32(count).bigEndianBytes)
        }
    }

    private static func appendMapHeader(count: Int, to data: inout Data) {
        if count <= 15 {
            data.append(0x80 | UInt8(count))
        } else if count <= Int(UInt16.max) {
            data.append(0xde)
            data.append(contentsOf: UInt16(count).bigEndianBytes)
        } else {
            data.append(0xdf)
            data.append(contentsOf: UInt32(count).bigEndianBytes)
        }
    }
}

private enum Keccak256 {
    nonisolated private static let rate = 136
    nonisolated private static let roundConstants: [UInt64] = [
        0x0000000000000001, 0x0000000000008082, 0x800000000000808a, 0x8000000080008000,
        0x000000000000808b, 0x0000000080000001, 0x8000000080008081, 0x8000000000008009,
        0x000000000000008a, 0x0000000000000088, 0x0000000080008009, 0x000000008000000a,
        0x000000008000808b, 0x800000000000008b, 0x8000000000008089, 0x8000000000008003,
        0x8000000000008002, 0x8000000000000080, 0x000000000000800a, 0x800000008000000a,
        0x8000000080008081, 0x8000000000008080, 0x0000000080000001, 0x8000000080008008
    ]

    nonisolated private static let rotationOffsets: [Int] = [
        0, 1, 62, 28, 27,
        36, 44, 6, 55, 20,
        3, 10, 43, 25, 39,
        41, 45, 15, 21, 8,
        18, 2, 61, 56, 14
    ]

    nonisolated static func hash(_ input: Data) -> Data {
        var state = [UInt64](repeating: 0, count: 25)
        var message = Array(input)
        message.append(0x01)
        while message.count % rate != rate - 1 {
            message.append(0x00)
        }
        message.append(0x80)

        for offset in stride(from: 0, to: message.count, by: rate) {
            for lane in 0..<(rate / 8) {
                var word: UInt64 = 0
                for byte in 0..<8 {
                    word |= UInt64(message[offset + lane * 8 + byte]) << UInt64(byte * 8)
                }
                state[lane] ^= word
            }
            permute(&state)
        }

        var output = Data()
        for lane in 0..<(rate / 8) {
            var word = state[lane]
            for _ in 0..<8 {
                output.append(UInt8(word & 0xff))
                word >>= 8
                if output.count == 32 {
                    return output
                }
            }
        }
        return output
    }

    nonisolated private static func permute(_ state: inout [UInt64]) {
        for round in 0..<24 {
            var c = [UInt64](repeating: 0, count: 5)
            var d = [UInt64](repeating: 0, count: 5)
            var b = [UInt64](repeating: 0, count: 25)

            for x in 0..<5 {
                c[x] = state[x] ^ state[x + 5] ^ state[x + 10] ^ state[x + 15] ^ state[x + 20]
            }
            for x in 0..<5 {
                d[x] = c[(x + 4) % 5] ^ rotateLeft(c[(x + 1) % 5], by: 1)
            }
            for y in 0..<5 {
                for x in 0..<5 {
                    state[x + 5 * y] ^= d[x]
                }
            }

            for y in 0..<5 {
                for x in 0..<5 {
                    let index = x + 5 * y
                    let newX = y
                    let newY = (2 * x + 3 * y) % 5
                    b[newX + 5 * newY] = rotateLeft(state[index], by: rotationOffsets[index])
                }
            }

            for y in 0..<5 {
                for x in 0..<5 {
                    state[x + 5 * y] = b[x + 5 * y] ^ ((~b[((x + 1) % 5) + 5 * y]) & b[((x + 2) % 5) + 5 * y])
                }
            }

            state[0] ^= roundConstants[round]
        }
    }

    nonisolated private static func rotateLeft(_ value: UInt64, by offset: Int) -> UInt64 {
        guard offset > 0 else { return value }
        return (value << UInt64(offset)) | (value >> UInt64(64 - offset))
    }
}

private extension FixedWidthInteger {
    nonisolated var bigEndianBytes: [UInt8] {
        withUnsafeBytes(of: self.bigEndian) { Array($0) }
    }
}

extension Data {
    nonisolated init(hlHex hex: String) throws {
        guard hex.count.isMultiple(of: 2) else {
            throw HyperliquidError.signing("Hex string must have an even number of characters.")
        }

        var bytes: [UInt8] = []
        bytes.reserveCapacity(hex.count / 2)

        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else {
                throw HyperliquidError.signing("Invalid hex byte.")
            }
            bytes.append(byte)
            index = next
        }

        self = Data(bytes)
    }

    nonisolated var hlHexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
