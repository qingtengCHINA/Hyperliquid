//
//  WalletManager.swift
//  Hyperliquid
//
//  Owns wallet identity and signing using Hyperliquid's recommended
//  **agent (API) wallet** pattern:
//
//    1. The user's main wallet (the funded account) approves an *agent wallet*
//       via an `approveAgent` action signed once.
//    2. The app generates the agent key locally and stores ONLY that key in the
//       Keychain. Day-to-day orders/cancels are signed by the agent.
//    3. The agent can trade but CANNOT withdraw funds, so a compromised device
//       cannot drain the account — it can be revoked from the main wallet.
//
//  This file establishes the state machine + the ActionSigning conformance.
//  Signing uses the local secp256k1 backend once an approved agent key is
//  configured. The app can import an already-approved agent private key; the
//  on-device approve/generate flow remains a later Phase 3 hardening step.
//

import Foundation
import Combine
import LocalAuthentication
import Security

@MainActor
final class WalletManager: ObservableObject, ActionSigning {
    enum State: Equatable {
        case locked                       // no wallet configured
        case readOnly(address: String)    // funded account address only, no signing key
        case agentReady(address: String)  // agent key present, ready to sign
    }

    @Published private(set) var state: State = .locked
    /// The funded main account address (read-only context, never its key).
    @Published private(set) var mainAddress: String?
    @Published private(set) var pendingAgentAddress: String?

    nonisolated var vaultAddress: String? { nil }

    private let keychain: KeychainStore
    private static let agentKeyName = "agent_private_key"
    private static let pendingAgentKeyName = "pending_agent_private_key"
    private static let readOnlyAddressKey = "hl_read_only_address"
    private static let pendingAgentAddressKey = "hl_pending_agent_address"

    init(keychain: KeychainStore = KeychainStore()) {
        self.keychain = keychain
        loadExistingAgent()
    }

    // MARK: - Lifecycle

    private func loadExistingAgent() {
        if let pending = UserDefaults.standard.string(forKey: Self.pendingAgentAddressKey),
           Self.isValidAddress(pending) {
            pendingAgentAddress = (try? Self.normalizedAddress(pending)) ?? pending
        }

        if let address = UserDefaults.standard.string(forKey: Self.readOnlyAddressKey),
           Self.isValidAddress(address) {
            let normalized = (try? Self.normalizedAddress(address)) ?? address
            mainAddress = normalized
            let hasAgentKey = ((try? keychain.data(for: Self.agentKeyName)) ?? nil) != nil
            state = hasAgentKey ? .agentReady(address: normalized) : .readOnly(address: normalized)
        } else {
            state = .locked
        }
    }

    /// Persist a freshly generated/imported agent key.
    func storeAgentKey(_ keyData: Data, address: String) throws {
        let normalized = try Self.normalizedAddress(address)
        try Self.validateAgentPrivateKey(keyData)
        try keychain.set(keyData, for: Self.agentKeyName)
        mainAddress = normalized
        UserDefaults.standard.set(normalized, forKey: Self.readOnlyAddressKey)
        state = .agentReady(address: normalized)
    }

    func importAgentPrivateKey(_ privateKeyHex: String, mainAddress address: String) throws {
        let keyData = try Self.agentPrivateKeyData(from: privateKeyHex)
        try storeAgentKey(keyData, address: address)
    }

    func generatePendingAgentKey(mainAddress address: String) throws -> String {
        let normalized = try Self.normalizedAddress(address)
        let keyData = try Self.generatePrivateKey()
        let agentAddress = try Secp256k1Signer.ethereumAddress(privateKeyData: keyData)

        try keychain.set(keyData, for: Self.pendingAgentKeyName)
        mainAddress = normalized
        pendingAgentAddress = agentAddress
        UserDefaults.standard.set(normalized, forKey: Self.readOnlyAddressKey)
        UserDefaults.standard.set(agentAddress, forKey: Self.pendingAgentAddressKey)

        if case .agentReady = state {
            return agentAddress
        }
        state = .readOnly(address: normalized)
        return agentAddress
    }

    func activatePendingAgentKeyAfterExchangeApproval() throws {
        guard let keyData = try keychain.data(for: Self.pendingAgentKeyName),
              let mainAddress
        else {
            throw HyperliquidError.signing("Generate and approve a pending agent key first.")
        }

        try storeAgentKey(keyData, address: mainAddress)
        try clearPendingAgentKey()
    }

    func clearPendingAgentKey() throws {
        try keychain.remove(Self.pendingAgentKeyName)
        pendingAgentAddress = nil
        UserDefaults.standard.removeObject(forKey: Self.pendingAgentAddressKey)
    }

    func clearAgentKey() throws {
        try keychain.remove(Self.agentKeyName)
        if let mainAddress {
            state = .readOnly(address: mainAddress)
        } else {
            state = .locked
        }
    }

    func reset() throws {
        try keychain.remove(Self.agentKeyName)
        try keychain.remove(Self.pendingAgentKeyName)
        mainAddress = nil
        pendingAgentAddress = nil
        UserDefaults.standard.removeObject(forKey: Self.readOnlyAddressKey)
        UserDefaults.standard.removeObject(forKey: Self.pendingAgentAddressKey)
        state = .locked
    }

    func setMainAddress(_ address: String) throws {
        let normalized = try Self.normalizedAddress(address)
        mainAddress = normalized
        UserDefaults.standard.set(normalized, forKey: Self.readOnlyAddressKey)

        if case .agentReady = state {
            return
        }
        state = .readOnly(address: normalized)
    }

    func clearMainAddress() {
        mainAddress = nil
        UserDefaults.standard.removeObject(forKey: Self.readOnlyAddressKey)
        if case .readOnly = state {
            state = .locked
        }
    }

    var accountAddress: String? {
        switch state {
        case .locked:
            return mainAddress
        case .readOnly(let address), .agentReady(let address):
            return mainAddress ?? address
        }
    }

    // MARK: - ActionSigning

    func sign(
        action: HyperliquidWireValue,
        nonce: Int,
        isMainnet: Bool,
        expiresAfter: Int?
    ) async throws -> EIP712Signature {
        try await requireBiometricConfirmation()

        let digest = try HyperliquidL1Signing.signingDigest(
            action: action,
            vaultAddress: vaultAddress,
            nonce: nonce,
            expiresAfter: expiresAfter,
            isMainnet: isMainnet
        )

        guard let keyData = try keychain.data(for: Self.agentKeyName) else {
            throw HyperliquidError.signing("Agent key is not configured.")
        }

        return try Secp256k1Signer.signDigest(digest, privateKeyData: keyData)
    }

    private func requireBiometricConfirmation() async throws {
        let context = LAContext()
        context.localizedCancelTitle = "取消"

        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            let reason = error?.localizedDescription ?? "Biometric authentication is not available."
            throw HyperliquidError.signing("Face ID / Touch ID is required before signing. \(reason)")
        }

        do {
            let approved = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "确认签名 Hyperliquid 交易动作"
            )
            guard approved else {
                throw HyperliquidError.signing("Biometric confirmation was not approved.")
            }
        } catch {
            throw HyperliquidError.signing(error.localizedDescription)
        }
    }

    // MARK: - Address validation

    nonisolated static func normalizedAddress(_ address: String) throws -> String {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidAddress(trimmed) else {
            throw HyperliquidError.decoding("Enter a valid 0x Ethereum address.")
        }
        return "0x" + trimmed.dropFirst(2).lowercased()
    }

    nonisolated static func isValidAddress(_ address: String) -> Bool {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 42, trimmed.lowercased().hasPrefix("0x") else { return false }
        return trimmed.dropFirst(2).allSatisfy { $0.isHexDigit }
    }

    nonisolated static func agentPrivateKeyData(from hex: String) throws -> Data {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = trimmed.lowercased().hasPrefix("0x") ? String(trimmed.dropFirst(2)) : trimmed
        guard body.count == 64, body.allSatisfy(\.isHexDigit) else {
            throw HyperliquidError.signing("Enter a 32-byte hex agent private key.")
        }
        return try Data(hlHex: body)
    }

    nonisolated private static func validateAgentPrivateKey(_ keyData: Data) throws {
        guard keyData.count == 32 else {
            throw HyperliquidError.signing("Agent private key must be exactly 32 bytes.")
        }

        let validationDigest = Data(repeating: 0x11, count: 32)
        _ = try Secp256k1Signer.signDigest(validationDigest, privateKeyData: keyData)
    }

    nonisolated private static func generatePrivateKey() throws -> Data {
        for _ in 0..<16 {
            var bytes = [UInt8](repeating: 0, count: 32)
            guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
                throw HyperliquidError.signing("Could not generate secure random bytes.")
            }
            let data = Data(bytes)
            if (try? validateAgentPrivateKey(data)) != nil {
                return data
            }
        }
        throw HyperliquidError.signing("Could not generate a valid secp256k1 private key.")
    }
}
