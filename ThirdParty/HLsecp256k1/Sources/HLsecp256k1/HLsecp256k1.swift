import Foundation
import libsecp256k1
import Security

public struct HLRecoverableSignature: Sendable {
    public let compactSignature: Data
    public let recoveryID: Int32
}

public enum HLsecp256k1Error: LocalizedError {
    case invalidDigestLength
    case invalidPrivateKeyLength
    case invalidPrivateKey
    case signingFailed
    case publicKeyCreationFailed
    case serializationFailed

    public var errorDescription: String? {
        switch self {
        case .invalidDigestLength:
            return "Expected a 32-byte digest."
        case .invalidPrivateKeyLength:
            return "Expected a 32-byte secp256k1 private key."
        case .invalidPrivateKey:
            return "Invalid secp256k1 private key."
        case .signingFailed:
            return "secp256k1 recoverable signing failed."
        case .publicKeyCreationFailed:
            return "secp256k1 public key creation failed."
        case .serializationFailed:
            return "secp256k1 signature serialization failed."
        }
    }
}

public enum HLsecp256k1 {
    nonisolated(unsafe) private static let context: OpaquePointer = {
        guard let context = secp256k1_context_create(UInt32(SECP256K1_CONTEXT_NONE)) else {
            fatalError("secp256k1_context_create failed")
        }

        var seed = [UInt8](repeating: 0, count: 32)
        if SecRandomCopyBytes(kSecRandomDefault, seed.count, &seed) == errSecSuccess {
            _ = secp256k1_context_randomize(context, seed)
            seed.withUnsafeMutableBufferPointer { buffer in
                buffer.initialize(repeating: 0)
            }
        }

        return context
    }()

    public static func signRecoverable(digest: Data, privateKey: Data) throws -> HLRecoverableSignature {
        guard digest.count == 32 else { throw HLsecp256k1Error.invalidDigestLength }
        guard privateKey.count == 32 else { throw HLsecp256k1Error.invalidPrivateKeyLength }

        let digestBytes = Array(digest)
        var privateKeyBytes = Array(privateKey)
        defer {
            privateKeyBytes.withUnsafeMutableBufferPointer { buffer in
                buffer.initialize(repeating: 0)
            }
        }

        guard secp256k1_ec_seckey_verify(context, privateKeyBytes).boolValue else {
            throw HLsecp256k1Error.invalidPrivateKey
        }

        var signature = secp256k1_ecdsa_recoverable_signature()
        guard secp256k1_ecdsa_sign_recoverable(
            context,
            &signature,
            digestBytes,
            privateKeyBytes,
            nil,
            nil
        ).boolValue else {
            throw HLsecp256k1Error.signingFailed
        }

        var compact = [UInt8](repeating: 0, count: 64)
        var recoveryID = Int32()
        guard secp256k1_ecdsa_recoverable_signature_serialize_compact(
            context,
            &compact,
            &recoveryID,
            &signature
        ).boolValue else {
            throw HLsecp256k1Error.serializationFailed
        }

        return HLRecoverableSignature(compactSignature: Data(compact), recoveryID: recoveryID)
    }

    public static func uncompressedPublicKey(privateKey: Data) throws -> Data {
        guard privateKey.count == 32 else { throw HLsecp256k1Error.invalidPrivateKeyLength }

        var privateKeyBytes = Array(privateKey)
        defer {
            privateKeyBytes.withUnsafeMutableBufferPointer { buffer in
                buffer.initialize(repeating: 0)
            }
        }

        guard secp256k1_ec_seckey_verify(context, privateKeyBytes).boolValue else {
            throw HLsecp256k1Error.invalidPrivateKey
        }

        var publicKey = secp256k1_pubkey()
        guard secp256k1_ec_pubkey_create(context, &publicKey, privateKeyBytes).boolValue else {
            throw HLsecp256k1Error.publicKeyCreationFailed
        }

        var output = [UInt8](repeating: 0, count: 65)
        var outputLength = output.count
        guard secp256k1_ec_pubkey_serialize(
            context,
            &output,
            &outputLength,
            &publicKey,
            UInt32(SECP256K1_EC_UNCOMPRESSED)
        ).boolValue else {
            throw HLsecp256k1Error.serializationFailed
        }

        return Data(output.prefix(outputLength))
    }
}

private extension Int32 {
    var boolValue: Bool { self != 0 }
}
