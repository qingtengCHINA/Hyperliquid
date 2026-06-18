//
//  Account.swift
//  Hyperliquid
//
//  Read-only account models for `clearinghouseState`.
//

import Foundation

nonisolated struct AccountState: Hashable {
    let address: String
    let marginSummary: MarginSummary
    let crossMarginSummary: MarginSummary
    let crossMaintenanceMarginUsed: Double?
    let withdrawable: Double?
    let positions: [PerpPosition]
    let time: Int64?

    var activePositions: [PerpPosition] {
        positions.filter { abs($0.size) > 0 }
    }
}

nonisolated struct PortfolioData: Hashable {
    var account: AccountState
    var openOrders: [OpenOrder]
    var fills: [UserFill]
}

nonisolated struct MarginSummary: Hashable {
    let accountValue: Double?
    let totalNotionalPosition: Double?
    let totalRawUsd: Double?
    let totalMarginUsed: Double?
}

nonisolated struct PerpPosition: Identifiable, Hashable {
    let coin: String
    let size: Double
    let entryPrice: Double?
    let positionValue: Double?
    let unrealizedPnl: Double?
    let returnOnEquity: Double?
    let liquidationPrice: Double?
    let marginUsed: Double?
    let leverage: PositionLeverage?
    let maxLeverage: Int?

    var id: String { coin }
    var direction: PositionDirection { size >= 0 ? .long : .short }
}

nonisolated enum PositionDirection: String, Hashable {
    case long = "Long"
    case short = "Short"
}

nonisolated struct PositionLeverage: Hashable {
    let type: String
    let value: Int?

    var title: String {
        guard let value else { return type.capitalized }
        return "\(value)x \(type.capitalized)"
    }
}

nonisolated struct OpenOrder: Identifiable, Hashable {
    let coin: String
    let side: OrderSide
    let limitPrice: Double?
    let size: Double?
    let originalSize: Double?
    let reduceOnly: Bool
    let orderID: Int64
    let timestamp: Int64?

    var id: Int64 { orderID }
    var date: Date? {
        guard let timestamp else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(timestamp) / 1_000)
    }
}

nonisolated struct UserFill: Identifiable, Hashable {
    let coin: String
    let price: Double?
    let size: Double?
    let side: OrderSide
    let time: Int64
    let direction: String
    let closedPnl: Double?
    let orderID: Int64?
    let tradeID: Int64?
    let fee: Double?
    let feeToken: String?
    let crossed: Bool?

    var id: String { "\(time)-\(tradeID ?? 0)-\(orderID ?? 0)" }
    var date: Date { Date(timeIntervalSince1970: TimeInterval(time) / 1_000) }
}

nonisolated struct UserFillsUpdate: Hashable {
    let fills: [UserFill]
    let isSnapshot: Bool
}

nonisolated enum OrderSide: String, Hashable {
    case buy = "B"
    case sell = "A"
    case unknown

    var title: String {
        switch self {
        case .buy: return "Buy"
        case .sell: return "Sell"
        case .unknown: return "Order"
        }
    }
}
