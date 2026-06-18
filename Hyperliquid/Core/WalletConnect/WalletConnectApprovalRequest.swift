//
//  WalletConnectApprovalRequest.swift
//  Hyperliquid
//
//  Minimal, testable WalletConnect signing model for approveAgent. Reown SDK
//  is linked; pairing/session transport and Project ID configuration remain
//  separate from this audited payload shape.
//

import Foundation

nonisolated struct WalletConnectConfiguration: Equatable {
    static let infoPlistProjectIDKey = "HLWalletConnectProjectID"

    let projectID: String

    init(projectID: String) throws {
        let trimmed = projectID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw HyperliquidError.signing("WalletConnect Project ID is not configured.")
        }
        self.projectID = trimmed
    }

    static func fromInfoDictionary(_ info: [String: Any]) -> WalletConnectConfiguration? {
        guard let value = info[infoPlistProjectIDKey] as? String else { return nil }
        return try? WalletConnectConfiguration(projectID: value)
    }
}

nonisolated enum WalletConnectReadiness: Equatable {
    case ready(projectID: String)
    case missingProjectID
    case sdkNotLinked(projectID: String)

    var title: String {
        switch self {
        case .ready:
            return "SDK 就绪"
        case .missingProjectID:
            return "未配置"
        case .sdkNotLinked:
            return "SDK 未接入"
        }
    }

    var detail: String {
        switch self {
        case .ready:
            return "WalletConnect 已具备项目配置和 SDK；pairing/session 接入完成前仍使用外部签名粘贴流程。"
        case .missingProjectID:
            return "缺少 \(WalletConnectConfiguration.infoPlistProjectIDKey)。需要 Reown/WalletConnect Project ID。"
        case .sdkNotLinked:
            return "已配置 Project ID，但工程尚未链接 Reown WalletConnect SDK 产品。"
        }
    }

    var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    static func evaluate(configuration: WalletConnectConfiguration?) -> WalletConnectReadiness {
        guard let configuration else { return .missingProjectID }
        #if canImport(WalletConnectSign)
        return .ready(projectID: configuration.projectID)
        #else
        return .sdkNotLinked(projectID: configuration.projectID)
        #endif
    }
}

nonisolated struct WalletConnectApprovalRequest: Hashable {
    static let method = "eth_signTypedData_v4"

    let accountAddress: String
    let chainID: String
    let method: String
    let params: [String]

    init(accountAddress: String, draft: ApproveAgentDraft) throws {
        let normalizedAddress = try WalletManager.normalizedAddress(accountAddress)
        self.accountAddress = normalizedAddress
        self.chainID = "eip155:\(draft.environment.signatureChainId)"
        self.method = Self.method
        self.params = [normalizedAddress, draft.typedDataJSONString]
    }

    var jsonObject: [String: Any] {
        [
            "chainId": chainID,
            "method": method,
            "params": params
        ]
    }

    var jsonString: String {
        guard let data = try? JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: data, encoding: .utf8)
        else {
            return String(describing: jsonObject)
        }
        return string
    }
}
