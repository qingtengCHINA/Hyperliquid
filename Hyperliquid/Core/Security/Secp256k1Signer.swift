//
//  Secp256k1Signer.swift
//  Hyperliquid
//
//  Thin adapter over the local HLsecp256k1 recoverable ECDSA signer.
//  The input is already the final Hyperliquid EIP-712 digest; do not hash it
//  again before signing.
//

import Foundation
import HLsecp256k1

nonisolated enum Secp256k1Signer {
    static func signDigest(_ digest: Data, privateKeyData: Data) throws -> EIP712Signature {
        guard digest.count == 32 else {
            throw HyperliquidError.signing("Expected a 32-byte EIP-712 digest.")
        }
        guard privateKeyData.count == 32 else {
            throw HyperliquidError.signing("Expected a 32-byte secp256k1 private key.")
        }

        let signature = try HLsecp256k1.signRecoverable(digest: digest, privateKey: privateKeyData)

        guard signature.compactSignature.count == 64 else {
            throw HyperliquidError.signing("Expected a 64-byte compact ECDSA signature.")
        }
        guard signature.recoveryID == 0 || signature.recoveryID == 1 else {
            throw HyperliquidError.signing("Unsupported ECDSA recovery id \(signature.recoveryID).")
        }

        let bytes = Array(signature.compactSignature)
        let r = Data(bytes[0..<32]).hlHexString
        let s = Data(bytes[32..<64]).hlHexString

        return EIP712Signature(
            r: "0x\(r)",
            s: "0x\(s)",
            v: 27 + Int(signature.recoveryID)
        )
    }

    static func ethereumAddress(privateKeyData: Data) throws -> String {
        let publicKey = try HLsecp256k1.uncompressedPublicKey(privateKey: privateKeyData)
        guard publicKey.count == 65, publicKey.first == 0x04 else {
            throw HyperliquidError.signing("Expected a 65-byte uncompressed public key.")
        }

        let hash = HyperliquidL1Signing.keccak256(Data(publicKey.dropFirst()))
        return "0x\(Data(hash.suffix(20)).hlHexString)"
    }
}
