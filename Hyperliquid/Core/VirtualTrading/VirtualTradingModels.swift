//
//  VirtualTradingModels.swift
//  HyperExchange
//
//  Data models for the virtual trading engine.
//  Codable migration: new fields have sensible defaults so old persisted data
//  decodes without crashing.
//

import Foundation

// MARK: - Margin Mode

enum MarginMode: String, Codable, CaseIterable {
    case cross, isolated
    var title: String {
        switch self {
        case .cross: return "全仓"
        case .isolated: return "逐仓"
        }
    }
}

// MARK: - Portfolio (enhanced with margin, leverage, funding)

struct VirtualPortfolio: Codable, Hashable {
    // 余额体系 (新)
    var totalEquity: Double           // 总权益 = 可用余额 + 已用保证金 + 未实现盈亏
    var availableBalance: Double      // 可用余额（可开新仓或抵御亏损）
    var usedMargin: Double            // 已用保证金（所有仓位冻结）
    
    // 兼容旧数据
    var startingBalance: Double
    var currentBalance: Double      // 保留：当前可用余额（旧含义）
    var totalPnL: Double
    var winCount: Int
    var lossCount: Int
    var totalTrades: Int

    // Analytics fields
    var peakBalance: Double
    var maxDrawdownPercent: Double
    var liquidationCount: Int
    var currentWinStreak: Int
    var currentLossStreak: Int
    var longestWinStreak: Int
    var longestLossStreak: Int
    var totalWinPnL: Double
    var totalLossPnL: Double

    // 新增：资金费率
    var totalFundingPaid: Double      // 累计支付资金费率
    var totalFundingReceived: Double  // 累计收到资金费率
    var maxLeverageUsed: Double

    var returnPercent: Double {
        guard startingBalance > 0 else { return 0 }
        return (totalEquity - startingBalance) / startingBalance * 100
    }

    var currentDrawdownPercent: Double {
        guard peakBalance > 0 else { return 0 }
        return (peakBalance - totalEquity) / peakBalance * 100
    }

    // MARK: - Codable migration

    enum CodingKeys: String, CodingKey {
        case startingBalance, currentBalance, totalPnL
        case winCount, lossCount, totalTrades
        case peakBalance, maxDrawdownPercent, liquidationCount
        case currentWinStreak, currentLossStreak
        case longestWinStreak, longestLossStreak
        case totalWinPnL, totalLossPnL
        case totalEquity, availableBalance, usedMargin
        case totalFundingPaid, totalFundingReceived, maxLeverageUsed
    }

    init(
        startingBalance: Double,
        currentBalance: Double,
        totalPnL: Double,
        winCount: Int,
        lossCount: Int,
        totalTrades: Int,
        peakBalance: Double = 0,
        maxDrawdownPercent: Double = 0,
        liquidationCount: Int = 0,
        currentWinStreak: Int = 0,
        currentLossStreak: Int = 0,
        longestWinStreak: Int = 0,
        longestLossStreak: Int = 0,
        totalWinPnL: Double = 0,
        totalLossPnL: Double = 0,
        totalEquity: Double? = nil,
        availableBalance: Double? = nil,
        usedMargin: Double? = nil,
        totalFundingPaid: Double = 0,
        totalFundingReceived: Double = 0,
        maxLeverageUsed: Double = 0
    ) {
        self.startingBalance = startingBalance
        self.currentBalance = currentBalance
        self.totalPnL = totalPnL
        self.winCount = winCount
        self.lossCount = lossCount
        self.totalTrades = totalTrades
        self.peakBalance = peakBalance
        self.maxDrawdownPercent = maxDrawdownPercent
        self.liquidationCount = liquidationCount
        self.currentWinStreak = currentWinStreak
        self.currentLossStreak = currentLossStreak
        self.longestWinStreak = longestWinStreak
        self.longestLossStreak = longestLossStreak
        self.totalWinPnL = totalWinPnL
        self.totalLossPnL = totalLossPnL
        self.totalFundingPaid = totalFundingPaid
        self.totalFundingReceived = totalFundingReceived
        self.maxLeverageUsed = maxLeverageUsed
        
        // 新余额体系：如果旧数据没有 totalEquity，用旧 currentBalance 推导
        let equity = totalEquity ?? currentBalance
        self.totalEquity = equity
        self.usedMargin = usedMargin ?? 0
        self.availableBalance = availableBalance ?? max(0, equity - self.usedMargin)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        startingBalance = try container.decode(Double.self, forKey: .startingBalance)
        currentBalance = try container.decode(Double.self, forKey: .currentBalance)
        totalPnL = try container.decode(Double.self, forKey: .totalPnL)
        winCount = try container.decode(Int.self, forKey: .winCount)
        lossCount = try container.decode(Int.self, forKey: .lossCount)
        totalTrades = try container.decode(Int.self, forKey: .totalTrades)

        peakBalance = try container.decodeIfPresent(Double.self, forKey: .peakBalance) ?? currentBalance
        maxDrawdownPercent = try container.decodeIfPresent(Double.self, forKey: .maxDrawdownPercent) ?? 0
        liquidationCount = try container.decodeIfPresent(Int.self, forKey: .liquidationCount) ?? 0
        currentWinStreak = try container.decodeIfPresent(Int.self, forKey: .currentWinStreak) ?? 0
        currentLossStreak = try container.decodeIfPresent(Int.self, forKey: .currentLossStreak) ?? 0
        longestWinStreak = try container.decodeIfPresent(Int.self, forKey: .longestWinStreak) ?? 0
        longestLossStreak = try container.decodeIfPresent(Int.self, forKey: .longestLossStreak) ?? 0
        totalWinPnL = try container.decodeIfPresent(Double.self, forKey: .totalWinPnL) ?? 0
        totalLossPnL = try container.decodeIfPresent(Double.self, forKey: .totalLossPnL) ?? 0

        totalFundingPaid = try container.decodeIfPresent(Double.self, forKey: .totalFundingPaid) ?? 0
        totalFundingReceived = try container.decodeIfPresent(Double.self, forKey: .totalFundingReceived) ?? 0
        maxLeverageUsed = try container.decodeIfPresent(Double.self, forKey: .maxLeverageUsed) ?? 0

        // 新余额体系迁移
        totalEquity = try container.decodeIfPresent(Double.self, forKey: .totalEquity) ?? currentBalance
        usedMargin = try container.decodeIfPresent(Double.self, forKey: .usedMargin) ?? 0
        availableBalance = try container.decodeIfPresent(Double.self, forKey: .availableBalance) ?? max(0, totalEquity - usedMargin)
    }
}

// MARK: - Position (enhanced with leverage, margin, liquidation)

struct VirtualPosition: Codable, Identifiable, Hashable {
    let coin: String
    let assetID: Int
    var size: Double
    var entryPrice: Double?
    let timestamp: Date

    // New fields
    var leverage: Double
    var marginMode: MarginMode
    var liquidationPrice: Double?
    var marginUsed: Double
    var unrealizedPnL: Double?
    var fundingCostAccrued: Double
    var stopLossPrice: Double?        // 用户设置的止损价
    var takeProfitPrice: Double?      // 用户设置的止盈价

    var id: String { coin }
    var isLong: Bool { size > 0 }
    var direction: String { size >= 0 ? "Long" : "Short" }
    var notionalValue: Double {
        guard let entry = entryPrice else { return 0 }
        return abs(size) * entry
    }

    enum CodingKeys: String, CodingKey {
        case coin, assetID, size, entryPrice, timestamp
        case leverage, marginMode, liquidationPrice, marginUsed, unrealizedPnL, fundingCostAccrued
        case stopLossPrice, takeProfitPrice
    }

    init(
        coin: String,
        assetID: Int,
        size: Double,
        entryPrice: Double?,
        timestamp: Date,
        leverage: Double = 1,
        marginMode: MarginMode = .cross,
        liquidationPrice: Double? = nil,
        marginUsed: Double = 0,
        unrealizedPnL: Double? = nil,
        fundingCostAccrued: Double = 0,
        stopLossPrice: Double? = nil,
        takeProfitPrice: Double? = nil
    ) {
        self.coin = coin
        self.assetID = assetID
        self.size = size
        self.entryPrice = entryPrice
        self.timestamp = timestamp
        self.leverage = leverage
        self.marginMode = marginMode
        self.liquidationPrice = liquidationPrice
        self.marginUsed = marginUsed
        self.unrealizedPnL = unrealizedPnL
        self.fundingCostAccrued = fundingCostAccrued
        self.stopLossPrice = stopLossPrice
        self.takeProfitPrice = takeProfitPrice
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        coin = try container.decode(String.self, forKey: .coin)
        assetID = try container.decode(Int.self, forKey: .assetID)
        size = try container.decode(Double.self, forKey: .size)
        entryPrice = try container.decodeIfPresent(Double.self, forKey: .entryPrice)
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        leverage = try container.decodeIfPresent(Double.self, forKey: .leverage) ?? 1
        marginMode = try container.decodeIfPresent(MarginMode.self, forKey: .marginMode) ?? .cross
        liquidationPrice = try container.decodeIfPresent(Double.self, forKey: .liquidationPrice)
        marginUsed = try container.decodeIfPresent(Double.self, forKey: .marginUsed) ?? 0
        unrealizedPnL = try container.decodeIfPresent(Double.self, forKey: .unrealizedPnL)
        fundingCostAccrued = try container.decodeIfPresent(Double.self, forKey: .fundingCostAccrued) ?? 0
        stopLossPrice = try container.decodeIfPresent(Double.self, forKey: .stopLossPrice)
        takeProfitPrice = try container.decodeIfPresent(Double.self, forKey: .takeProfitPrice)
    }
}

// MARK: - Open Order

struct VirtualOpenOrder: Codable, Identifiable, Hashable {
    let id: String
    let coin: String
    let assetID: Int
    let isBuy: Bool
    let limitPrice: Double
    let size: Double
    let reduceOnly: Bool
    let timestamp: Date
    var reservedMargin: Double = 0

    var side: String { isBuy ? "Buy" : "Sell" }
}

// MARK: - Trade (enhanced with leverage, liquidation)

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

    // New fields
    var realizedPnL: Double?
    var isLiquidated: Bool
    var leverage: Double
    var marginMode: MarginMode
    var fundingCostAtClose: Double?    // 平仓时的累计资金成本

    var side: String { isBuy ? "Buy" : "Sell" }
    var notional: Double { price * size }
    var tradeType: String { isMarket ? "Market" : "Limit" }

    enum CodingKeys: String, CodingKey {
        case id, coin, assetID, isBuy, price, size, reduceOnly, timestamp, isMarket
        case realizedPnL, isLiquidated, leverage, marginMode, fundingCostAtClose
    }

    init(
        id: String,
        coin: String,
        assetID: Int,
        isBuy: Bool,
        price: Double,
        size: Double,
        reduceOnly: Bool,
        timestamp: Date,
        isMarket: Bool,
        realizedPnL: Double? = nil,
        isLiquidated: Bool = false,
        leverage: Double = 1,
        marginMode: MarginMode = .cross,
        fundingCostAtClose: Double? = nil
    ) {
        self.id = id
        self.coin = coin
        self.assetID = assetID
        self.isBuy = isBuy
        self.price = price
        self.size = size
        self.reduceOnly = reduceOnly
        self.timestamp = timestamp
        self.isMarket = isMarket
        self.realizedPnL = realizedPnL
        self.isLiquidated = isLiquidated
        self.leverage = leverage
        self.marginMode = marginMode
        self.fundingCostAtClose = fundingCostAtClose
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        coin = try container.decode(String.self, forKey: .coin)
        assetID = try container.decode(Int.self, forKey: .assetID)
        isBuy = try container.decode(Bool.self, forKey: .isBuy)
        price = try container.decode(Double.self, forKey: .price)
        size = try container.decode(Double.self, forKey: .size)
        reduceOnly = try container.decode(Bool.self, forKey: .reduceOnly)
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        isMarket = try container.decode(Bool.self, forKey: .isMarket)
        realizedPnL = try container.decodeIfPresent(Double.self, forKey: .realizedPnL)
        isLiquidated = try container.decodeIfPresent(Bool.self, forKey: .isLiquidated) ?? false
        leverage = try container.decodeIfPresent(Double.self, forKey: .leverage) ?? 1
        marginMode = try container.decodeIfPresent(MarginMode.self, forKey: .marginMode) ?? .cross
        fundingCostAtClose = try container.decodeIfPresent(Double.self, forKey: .fundingCostAtClose)
    }
}

// MARK: - Funding Rate Snapshot

struct FundingRateSnapshot: Codable, Hashable {
    let coin: String
    let rate: Double          // e.g., 0.0001 = 0.01%
    let timestamp: Date
}
