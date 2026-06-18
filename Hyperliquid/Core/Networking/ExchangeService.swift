//
//  ExchangeService.swift
//  Hyperliquid
//
//  Writes to the `exchange` POST endpoint. Every action is authenticated with
//  an EIP-712 signature over the action payload + a millisecond nonce.
//
//  Request envelope:
//    { "action": {...}, "nonce": <ms>, "signature": {r,s,v}, "vaultAddress"?, "expiresAfter"? }
//
//  Write actions always go through `ActionSigning` first. UI gates decide when
//  a user may submit a real order; this service never sends an unsigned action.
//
//  Docs: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/exchange-endpoint
//

import Foundation

/// Time-in-force for limit orders.
enum TimeInForce: String, CaseIterable, Identifiable {
    case gtc = "Gtc"   // good-til-cancelled
    case ioc = "Ioc"   // immediate-or-cancel
    case alo = "Alo"   // add-liquidity-only (post-only)

    var id: String { rawValue }

    var title: String {
        switch self {
        case .alo: return "Post Only"
        case .ioc: return "IOC"
        case .gtc: return "GTC"
        }
    }
}

enum TriggerTpsl: String, Hashable {
    case takeProfit = "tp"
    case stopLoss = "sl"

    var title: String {
        switch self {
        case .takeProfit: return "Take Profit"
        case .stopLoss: return "Stop Loss"
        }
    }
}

struct TriggerOrderRequest: Hashable {
    let triggerPrice: Double
    let isMarket: Bool
    let tpsl: TriggerTpsl
}

/// A single order request, pre-encoding.
struct OrderRequest {
    let coin: String
    /// Hyperliquid perp asset id (`meta.universe` index). Encoded as `a`.
    let assetID: Int
    let isBuy: Bool
    let price: Double
    let size: Double
    let reduceOnly: Bool
    let tif: TimeInForce
    var trigger: TriggerOrderRequest? = nil
    var clientOrderId: String?
}

struct ModifyOrderRequest {
    let oid: Int
    let order: OrderRequest
}

struct ExchangeResponse: Hashable {
    let type: String
    let statuses: [ExchangeStatus]

    nonisolated var userSummary: String {
        statuses.map(\.userSummary).joined(separator: "\n")
    }

    nonisolated static func parse(_ json: [String: Any]) throws -> ExchangeResponse {
        if let status = json["status"] as? String, status != "ok" {
            throw HyperliquidError.exchange(Self.describe(json["response"] ?? json["error"] ?? status))
        }

        guard let response = json["response"] as? [String: Any],
              let type = response["type"] as? String
        else {
            throw HyperliquidError.decoding("Unexpected exchange response shape")
        }

        guard let data = response["data"] as? [String: Any],
              let rawStatuses = data["statuses"] as? [Any]
        else {
            return ExchangeResponse(type: type, statuses: [.success])
        }

        return ExchangeResponse(
            type: type,
            statuses: rawStatuses.map(ExchangeStatus.parse)
        )
    }

    nonisolated private static func describe(_ value: Any?) -> String {
        if let string = value as? String { return string }
        if let dict = value as? [String: Any],
           let data = try? JSONSerialization.data(withJSONObject: dict),
           let string = String(data: data, encoding: .utf8) {
            return string
        }
        return String(describing: value ?? "unknown error")
    }
}

enum ExchangeStatus: Hashable {
    case resting(oid: Int)
    case filled(totalSize: Double, averagePrice: Double, oid: Int?)
    case success
    case error(String)
    case unknown(String)

    nonisolated var userSummary: String {
        switch self {
        case .resting(let oid):
            return "挂单成功: oid \(oid)"
        case .filled(let totalSize, let averagePrice, let oid):
            let size = totalSize.formatted(.number.precision(.significantDigits(2...8)))
            let price = averagePrice.formatted(.number.precision(.significantDigits(2...8)))
            if let oid {
                return "已成交: \(size) @ \(price) (oid \(oid))"
            }
            return "已成交: \(size) @ \(price)"
        case .success:
            return "操作成功"
        case .error(let message):
            return ExchangeUserMessage.summary(for: message)
        case .unknown(let message):
            return "交易所返回: \(message)"
        }
    }

    nonisolated static func parse(_ raw: Any) -> ExchangeStatus {
        if let string = raw as? String {
            return string == "success" ? .success : .unknown(string)
        }

        guard let dict = raw as? [String: Any] else {
            return .unknown(String(describing: raw))
        }

        if let error = dict["error"] as? String {
            return .error(error)
        }
        if let resting = dict["resting"] as? [String: Any],
           let oid = resting.int("oid") {
            return .resting(oid: oid)
        }
        if let filled = dict["filled"] as? [String: Any],
           let totalSize = filled.double("totalSz"),
           let averagePrice = filled.double("avgPx") {
            return .filled(
                totalSize: totalSize,
                averagePrice: averagePrice,
                oid: filled.int("oid")
            )
        }

        return .unknown(String(describing: dict))
    }
}

nonisolated private struct ExchangeAction {
    let json: [String: Any]
    let wire: HyperliquidWireValue
}

nonisolated struct ApproveAgentDraft: Hashable {
    static let defaultMaxAgeSeconds: TimeInterval = 10 * 60
    static let maxAgentBaseNameCharacters = 16

    let agentAddress: String
    let agentName: String
    let nonce: Int
    let environment: HyperliquidEnvironment

    init(agentAddress: String, agentName: String?, nonce: Int, environment: HyperliquidEnvironment) throws {
        self.agentAddress = try WalletManager.normalizedAddress(agentAddress)
        let normalizedAgentName = agentName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        try Self.validateAgentName(normalizedAgentName)
        self.agentName = normalizedAgentName
        self.nonce = nonce
        self.environment = environment
    }

    static func agentNameWithExpiration(baseName: String, validUntil: Date) throws -> String {
        let trimmedBaseName = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        try validateAgentBaseName(trimmedBaseName)
        let timestamp = Int(validUntil.timeIntervalSince1970 * 1000)
        return "\(trimmedBaseName) valid_until \(timestamp)"
    }

    var actionJSON: [String: Any] {
        var action: [String: Any] = [
            "type": "approveAgent",
            "agentAddress": agentAddress,
            "nonce": nonce,
            "signatureChainId": signatureChainIdHex,
            "hyperliquidChain": environment.displayName
        ]
        if !agentName.isEmpty {
            action["agentName"] = agentName
        }
        return action
    }

    var typedDataJSON: [String: Any] {
        [
            "types": [
                "HyperliquidTransaction:ApproveAgent": [
                    ["name": "hyperliquidChain", "type": "string"],
                    ["name": "agentAddress", "type": "address"],
                    ["name": "agentName", "type": "string"],
                    ["name": "nonce", "type": "uint64"]
                ],
                "EIP712Domain": [
                    ["name": "name", "type": "string"],
                    ["name": "version", "type": "string"],
                    ["name": "chainId", "type": "uint256"],
                    ["name": "verifyingContract", "type": "address"]
                ]
            ],
            "primaryType": "HyperliquidTransaction:ApproveAgent",
            "domain": [
                "name": "HyperliquidSignTransaction",
                "version": "1",
                "chainId": environment.signatureChainId,
                "verifyingContract": "0x0000000000000000000000000000000000000000"
            ],
            "message": [
                "hyperliquidChain": environment.displayName,
                "agentAddress": agentAddress,
                "agentName": agentName,
                "nonce": nonce
            ]
        ]
    }

    var typedDataJSONString: String {
        Self.prettyJSONString(typedDataJSON)
    }

    var actionJSONString: String {
        Self.prettyJSONString(actionJSON)
    }

    func isExpired(now: Date = Date(), maxAgeSeconds: TimeInterval = Self.defaultMaxAgeSeconds) -> Bool {
        let createdAt = Date(timeIntervalSince1970: TimeInterval(nonce) / 1000)
        return now.timeIntervalSince(createdAt) > maxAgeSeconds
    }

    var expirationSummary: String {
        "\(Int(Self.defaultMaxAgeSeconds / 60))分钟"
    }

    private var signatureChainIdHex: String {
        "0x\(String(environment.signatureChainId, radix: 16))"
    }

    private static func validateAgentName(_ name: String) throws {
        guard !name.isEmpty else { return }
        let baseName = name.replacingOccurrences(
            of: #" valid_until \d+$"#,
            with: "",
            options: .regularExpression
        )
        try validateAgentBaseName(baseName)
    }

    private static func validateAgentBaseName(_ baseName: String) throws {
        guard !baseName.isEmpty else {
            throw HyperliquidError.signing("Agent name is required when setting an expiration.")
        }
        guard baseName.count <= maxAgentBaseNameCharacters else {
            throw HyperliquidError.signing("Agent name must be \(maxAgentBaseNameCharacters) characters or fewer before the expiration suffix.")
        }
    }

    private static func prettyJSONString(_ object: Any) -> String {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: data, encoding: .utf8)
        else {
            return String(describing: object)
        }
        return string
    }
}

actor ExchangeService {
    private let environment: HyperliquidEnvironment
    private let session: URLSession
    private let signer: ActionSigning
    private let agentActionExpiryMilliseconds: Int?
    private var lastNonce: Int = 0

    init(environment: HyperliquidEnvironment = .mainnet,
         signer: ActionSigning,
         session: URLSession = .shared,
         agentActionExpiryMilliseconds: Int? = 30_000) {
        self.environment = environment
        self.session = session
        self.signer = signer
        self.agentActionExpiryMilliseconds = agentActionExpiryMilliseconds
    }

    /// Place one or more orders after the signer returns a valid signature.
    func placeOrders(_ orders: [OrderRequest], grouping: String = "na") async throws -> ExchangeResponse {
        let action = try buildOrderAction(orders, grouping: grouping)
        return try await send(action: action)
    }

    /// Cancel orders by (asset id, oid).
    func cancelOrders(_ cancels: [(assetID: Int, oid: Int)]) async throws -> ExchangeResponse {
        let cancelValues: [HyperliquidWireValue] = cancels.map { cancel in
            .map([
                ("a", .int(Int64(cancel.assetID))),
                ("o", .int(Int64(cancel.oid)))
            ])
        }
        let action = ExchangeAction(
            json: [
                "type": "cancel",
                "cancels": cancelValues.map(\.jsonObject)
            ],
            wire: .map([
                ("type", .string("cancel")),
                ("cancels", .array(cancelValues))
            ])
        )
        return try await send(action: action)
    }

    /// Modify one or more existing orders. Encoded as Hyperliquid's `batchModify`
    /// action because that is the path used by the official SDK for single and
    /// bulk modifies.
    func modifyOrders(_ modifies: [ModifyOrderRequest], alwaysPlace: Bool = false) async throws -> ExchangeResponse {
        let modifyValues: [HyperliquidWireValue] = try modifies.map { modify in
            .map([
                ("oid", .int(Int64(modify.oid))),
                ("order", try encodeOrder(modify.order))
            ])
        }

        var json: [String: Any] = [
            "type": "batchModify",
            "modifies": modifyValues.map(\.jsonObject)
        ]
        var wireFields: [(String, HyperliquidWireValue)] = [
            ("type", .string("batchModify")),
            ("modifies", .array(modifyValues))
        ]

        if alwaysPlace {
            json["a"] = true
            wireFields.append(("a", .bool(true)))
        }

        return try await send(action: ExchangeAction(
            json: json,
            wire: .map(wireFields)
        ))
    }

    /// Update cross or isolated leverage on a perp asset.
    func updateLeverage(assetID: Int, isCross: Bool, leverage: Int) async throws -> ExchangeResponse {
        guard leverage > 0 else {
            throw HyperliquidError.exchange("Leverage must be greater than 0")
        }

        let action = ExchangeAction(
            json: [
                "type": "updateLeverage",
                "asset": assetID,
                "isCross": isCross,
                "leverage": leverage
            ],
            wire: .map([
                ("type", .string("updateLeverage")),
                ("asset", .int(Int64(assetID))),
                ("isCross", .bool(isCross)),
                ("leverage", .int(Int64(leverage)))
            ])
        )
        return try await send(action: action)
    }

    /// Add or remove margin from an isolated perp position. `amountUSDC` is
    /// encoded as signed USDC micros (`ntli`), so 1.0 USDC becomes 1_000_000
    /// and -1.0 USDC removes margin.
    func updateIsolatedMargin(assetID: Int, amountUSDC: Double) async throws -> ExchangeResponse {
        let ntli = try encodeUSDCMicros(amountUSDC)
        guard ntli != 0 else {
            throw HyperliquidError.exchange("Isolated margin amount must not be 0")
        }

        let action = ExchangeAction(
            json: [
                "type": "updateIsolatedMargin",
                "asset": assetID,
                "isBuy": true,
                "ntli": ntli
            ],
            wire: .map([
                ("type", .string("updateIsolatedMargin")),
                ("asset", .int(Int64(assetID))),
                ("isBuy", .bool(true)),
                ("ntli", .int(Int64(ntli)))
            ])
        )
        return try await send(action: action)
    }

    /// Schedule cancellation of all open orders, or clear a pending scheduled
    /// cancel when `time` is nil. Hyperliquid requires scheduled times to be at
    /// least 5 seconds in the future.
    func scheduleCancel(time: Int?) async throws -> ExchangeResponse {
        var json: [String: Any] = [
            "type": "scheduleCancel"
        ]
        var wireFields: [(String, HyperliquidWireValue)] = [
            ("type", .string("scheduleCancel"))
        ]

        if let time {
            json["time"] = time
            wireFields.append(("time", .int(Int64(time))))
        }

        let action = ExchangeAction(
            json: json,
            wire: .map(wireFields)
        )
        return try await send(action: action)
    }

    /// Submit a main-wallet-signed approveAgent action. This is user-signed EIP-712
    /// typed data, not an agent-signed L1 action, so it intentionally bypasses
    /// `ActionSigning`.
    func approveAgent(_ draft: ApproveAgentDraft, signature: EIP712Signature) async throws -> ExchangeResponse {
        try await sendUserSignedAction(action: draft.actionJSON, nonce: draft.nonce, signature: signature)
    }

    // MARK: - Encoding

    private func buildOrderAction(_ orders: [OrderRequest], grouping: String) throws -> ExchangeAction {
        let encoded: [HyperliquidWireValue] = try orders.map(encodeOrder)

        let wire: HyperliquidWireValue = .map([
            ("type", .string("order")),
            ("orders", .array(encoded)),
            ("grouping", .string(grouping))
        ])

        return ExchangeAction(
            json: [
                "type": "order",
                "orders": encoded.map(\.jsonObject),
                "grouping": grouping
            ],
            wire: wire
        )
    }

    private func encodeOrder(_ order: OrderRequest) throws -> HyperliquidWireValue {
        let orderType: HyperliquidWireValue
        if let trigger = order.trigger {
            orderType = .map([
                ("trigger", .map([
                    ("triggerPx", .string(try HyperliquidL1Signing.floatToWire(trigger.triggerPrice))),
                    ("isMarket", .bool(trigger.isMarket)),
                    ("tpsl", .string(trigger.tpsl.rawValue))
                ]))
            ])
        } else {
            orderType = .map([
                ("limit", .map([
                    ("tif", .string(order.tif.rawValue))
                ]))
            ])
        }

        var fields: [(String, HyperliquidWireValue)] = [
            ("a", .int(Int64(order.assetID))),
            ("b", .bool(order.isBuy)),
            ("p", .string(try HyperliquidL1Signing.floatToWire(order.price))),
            ("s", .string(try HyperliquidL1Signing.floatToWire(order.size))),
            ("r", .bool(order.reduceOnly)),
            ("t", orderType)
        ]
        if let clientOrderId = order.clientOrderId {
            fields.append(("c", .string(clientOrderId)))
        }
        return .map(fields)
    }

    private func encodeUSDCMicros(_ amount: Double) throws -> Int {
        guard amount.isFinite else {
            throw HyperliquidError.exchange("USDC amount must be finite")
        }

        let scaled = amount * 1_000_000
        let rounded = scaled.rounded()
        guard abs(scaled - rounded) < 1e-7 else {
            throw HyperliquidError.exchange("USDC amount cannot have more than 6 decimals")
        }
        return Int(rounded)
    }

    // MARK: - Transport

    private func send(action: ExchangeAction) async throws -> ExchangeResponse {
        let nonce = nextNonce()
        let expiresAfter = agentActionExpiryMilliseconds.map { nonce + $0 }
        let signature = try await signer.sign(action: action.wire,
                                              nonce: nonce,
                                              isMainnet: environment == .mainnet,
                                              expiresAfter: expiresAfter)

        var envelope: [String: Any] = [
            "action": action.json,
            "nonce": nonce,
            "signature": signature.asJSON
        ]
        if let expiresAfter { envelope["expiresAfter"] = expiresAfter }
        if let vault = signer.vaultAddress { envelope["vaultAddress"] = vault }

        return try await post(envelope: envelope)
    }

    private func sendUserSignedAction(action: [String: Any], nonce: Int, signature: EIP712Signature) async throws -> ExchangeResponse {
        let envelope: [String: Any] = [
            "action": action,
            "nonce": nonce,
            "signature": signature.asJSON
        ]
        return try await post(envelope: envelope)
    }

    private func post(envelope: [String: Any]) async throws -> ExchangeResponse {
        var request = URLRequest(url: environment.exchangeURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: envelope)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw HyperliquidError.http(status: status,
                                        message: String(data: data, encoding: .utf8) ?? "")
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw HyperliquidError.decoding("Expected JSON object from exchange")
        }
        return try ExchangeResponse.parse(obj)
    }

    private func nextNonce() -> Int {
        let now = Int(Date().timeIntervalSince1970 * 1000)
        let nonce = max(now, lastNonce + 1)
        lastNonce = nonce
        return nonce
    }
}

private extension Dictionary where Key == String, Value == Any {
    nonisolated func double(_ key: String) -> Double? {
        if let d = self[key] as? Double { return d }
        if let i = self[key] as? Int { return Double(i) }
        if let i = self[key] as? Int64 { return Double(i) }
        if let s = self[key] as? String { return Double(s) }
        return nil
    }

    nonisolated func int(_ key: String) -> Int? {
        if let i = self[key] as? Int { return i }
        if let i = self[key] as? Int64 { return Int(i) }
        if let d = self[key] as? Double { return Int(d) }
        if let s = self[key] as? String { return Int(s) }
        return nil
    }
}
