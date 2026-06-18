//
//  HyperliquidEnvironment.swift
//  Hyperliquid
//
//  Endpoint configuration for Hyperliquid's APIs.
//
//  Surfaces:
//    • info     — POST /info, public market + account reads, no auth.
//    • exchange — POST /exchange, EIP-712 signed actions (orders, cancels…).
//    • ws       — live subscriptions (prices, book, fills, user events).
//    • evmRPC   — HyperEVM JSON-RPC (HYPE gas, contracts, token swaps).
//
//  Docs: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api
//

import Foundation

nonisolated enum HyperliquidEnvironment: String, CaseIterable, Identifiable {
    case mainnet
    case testnet

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mainnet: return "Mainnet"
        case .testnet: return "Testnet"
        }
    }

    private var apiHost: String {
        switch self {
        case .mainnet: return "https://api.hyperliquid.xyz"
        case .testnet: return "https://api.hyperliquid-testnet.xyz"
        }
    }

    var infoURL: URL { URL(string: "\(apiHost)/info")! }
    var exchangeURL: URL { URL(string: "\(apiHost)/exchange")! }

    var webSocketURL: URL {
        switch self {
        case .mainnet: return URL(string: "wss://api.hyperliquid.xyz/ws")!
        case .testnet: return URL(string: "wss://api.hyperliquid-testnet.xyz/ws")!
        }
    }

    /// HyperEVM JSON-RPC endpoint.
    var evmRPCURL: URL {
        switch self {
        case .mainnet: return URL(string: "https://rpc.hyperliquid.xyz/evm")!
        case .testnet: return URL(string: "https://rpc.hyperliquid-testnet.xyz/evm")!
        }
    }

    /// EIP-712 chain id used by Hyperliquid for L1 action signing.
    /// (HyperEVM contract calls use the EVM chain id instead — see README.)
    var signatureChainId: Int {
        switch self {
        case .mainnet: return 0xa4b1   // 42161
        case .testnet: return 0x66eee  // 421614
        }
    }
}
