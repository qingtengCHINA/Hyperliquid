//
//  ActionSigning.swift
//  Hyperliquid
//
//  Abstraction over EIP-712 action signing so `ExchangeService` stays
//  independent of the concrete crypto backend.
//

import Foundation

/// An ECDSA signature in the {r, s, v} shape the exchange envelope expects.
nonisolated struct EIP712Signature {
    let r: String  // 0x-prefixed 32-byte hex
    let s: String  // 0x-prefixed 32-byte hex
    let v: Int     // 27 or 28

    var asJSON: [String: Any] { ["r": r, "s": s, "v": v] }

    nonisolated static func parse(_ text: String) throws -> EIP712Signature {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw HyperliquidError.signing("Paste a signature JSON object or 65-byte hex signature.")
        }

        if let signature = try parseJSONString(trimmed) {
            return signature
        }
        return try parseCompactHex(trimmed)
    }

    nonisolated private static func parseJSONString(_ text: String) throws -> EIP712Signature? {
        guard let data = text.data(using: .utf8) else { return nil }
        let raw: Any
        do {
            raw = try JSONSerialization.jsonObject(with: data)
        } catch {
            return nil
        }

        if let compact = raw as? String {
            return try parseCompactHex(compact)
        }

        guard let object = raw as? [String: Any] else {
            throw HyperliquidError.signing("Signature JSON must be an object with r, s, and v.")
        }
        guard let r = object["r"] as? String,
              let s = object["s"] as? String
        else {
            throw HyperliquidError.signing("Signature JSON must include r and s.")
        }

        let v: Int
        if let int = object["v"] as? Int {
            v = int
        } else if let string = object["v"] as? String {
            let body = string.lowercased().hasPrefix("0x") ? String(string.dropFirst(2)) : string
            guard let parsed = Int(body, radix: string.lowercased().hasPrefix("0x") ? 16 : 10) else {
                throw HyperliquidError.signing("Signature v must be 27 or 28.")
            }
            v = parsed
        } else {
            throw HyperliquidError.signing("Signature JSON must include v.")
        }

        return EIP712Signature(
            r: try normalizedWordHex(r, field: "r"),
            s: try normalizedWordHex(s, field: "s"),
            v: try normalizedV(v)
        )
    }

    nonisolated private static func parseCompactHex(_ text: String) throws -> EIP712Signature {
        let body = text.lowercased().hasPrefix("0x") ? String(text.dropFirst(2)) : text
        guard body.count == 130, body.allSatisfy(\.isHexDigit) else {
            throw HyperliquidError.signing("Compact signature must be 65 bytes: 0x + r + s + v.")
        }

        let rEnd = body.index(body.startIndex, offsetBy: 64)
        let sEnd = body.index(rEnd, offsetBy: 64)
        let r = String(body[..<rEnd])
        let s = String(body[rEnd..<sEnd])
        let vHex = String(body[sEnd...])
        guard let v = Int(vHex, radix: 16) else {
            throw HyperliquidError.signing("Could not parse signature v.")
        }
        return EIP712Signature(r: "0x\(r)", s: "0x\(s)", v: try normalizedV(v))
    }

    nonisolated private static func normalizedWordHex(_ value: String, field: String) throws -> String {
        let body = value.lowercased().hasPrefix("0x") ? String(value.dropFirst(2)) : value
        guard body.count == 64, body.allSatisfy(\.isHexDigit) else {
            throw HyperliquidError.signing("Signature \(field) must be a 32-byte hex string.")
        }
        return "0x\(body.lowercased())"
    }

    nonisolated private static func normalizedV(_ value: Int) throws -> Int {
        if value == 0 || value == 1 { return value + 27 }
        if value == 27 || value == 28 { return value }
        throw HyperliquidError.signing("Signature v must be 27 or 28.")
    }
}

protocol ActionSigning {
    /// Address whose subaccount/vault the action targets, if any.
    nonisolated var vaultAddress: String? { get }

    /// Sign a Hyperliquid L1 action.
    /// - Implementation hashes the ordered action (msgpack + keccak256), wraps
    ///   it in Hyperliquid's phantom-agent EIP-712 payload, and signs with the
    ///   agent wallet's secp256k1 key, returning {r,s,v}.
    func sign(
        action: HyperliquidWireValue,
        nonce: Int,
        isMainnet: Bool,
        expiresAfter: Int?
    ) async throws -> EIP712Signature
}
