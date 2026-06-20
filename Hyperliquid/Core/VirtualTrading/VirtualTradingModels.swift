//
//  VirtualTradingModels.swift
//  HyperExchange
//
//  Data models for the virtual trading engine.
//

import Foundation

struct VirtualPortfolio: Codable, Hashable {
    var startingBalance: Double
    var currentBalance: Double
    var totalPnL: Double
    var winCount: Int
    var lossCount: Int
    var totalTrades: Int

    var returnPercent: Double {
        guard startingBalance > 0 else { return 0 }
        return (currentBalance - startingBalance) / startingBalance * 100
    }
}

struct VirtualPosition: Codable, Identifiable, Hashable {
    let coin: String
    let assetID: Int
    var size: Double
    var entryPrice: Double?
    let timestamp: Date

    var id: String { coin }
    var isLong: Bool { size > 0 }
    var direction: String { size >= 0 ? "Long" : "Short" }
}

struct VirtualOpenOrder: Codable, Identifiable, Hashable {
    let id: String
    let coin: String
    let assetID: Int
    let isBuy: Bool
    let limitPrice: Double
    let size: Double
    let reduceOnly: Bool
    let timestamp: Date

    var side: String { isBuy ? "Buy" : "Sell" }
}

struct VirtualTrade: Codable, Identifiable, Hashable {
    let id: String
    let coin: String
    let assetID: Int
    let isBuy: Bool
    let price: Double
    let size: Double
    let reduceOnly: Bool
    let timestamp: Date
    let isMarket: Bool

    var side: String { isBuy ? "Buy" : "Sell" }
    var notional: Double { price * size }
    var tradeType: String { isMarket ? "Market" : "Limit" }
}
