//
//  VirtualTradingEngine.swift
//  HyperExchange
//
//  Local virtual trading engine. No real money, no wallet, no signing.
//  Matches orders against live Hyperliquid market data for educational use.
//  Upgraded: real leverage, margin, liquidation, and funding rate simulation.
//

import Foundation
import Combine

/// Margin tier configuration (simplified from Hyperliquid marginTables)
struct EngineMarginTier {
    let maxNotional: Double
    let initialMarginRate: Double      // e.g., 0.02 for 50x
    let maintenanceMarginRate: Double // e.g., 0.006 for ~166x max, 0.01 for 100x
}

/// Default margin tiers (approximate Hyperliquid BTC-style tiers)
extension EngineMarginTier {
    static let defaultTiers: [EngineMarginTier] = [
        EngineMarginTier(maxNotional: 50_000,   initialMarginRate: 0.02,  maintenanceMarginRate: 0.006),
        EngineMarginTier(maxNotional: 250_000,  initialMarginRate: 0.025, maintenanceMarginRate: 0.01),
        EngineMarginTier(maxNotional: 1_000_000, initialMarginRate: 0.05,  maintenanceMarginRate: 0.02),
        EngineMarginTier(maxNotional: 2_000_000, initialMarginRate: 0.1,   maintenanceMarginRate: 0.05),
        EngineMarginTier(maxNotional: .infinity, initialMarginRate: 0.2,   maintenanceMarginRate: 0.1)
    ]
    
    static func tier(forNotional notional: Double) -> EngineMarginTier {
        for tier in defaultTiers {
            if notional <= tier.maxNotional { return tier }
        }
        return defaultTiers.last!
    }
    
    static func maxLeverage(forNotional notional: Double) -> Double {
        let tier = Self.tier(forNotional: notional)
        return floor(1.0 / tier.initialMarginRate)
    }
}

/// Persisted virtual trading portfolio.
@MainActor
final class VirtualTradingEngine: ObservableObject {
    // MARK: - Published state
    @Published private(set) var portfolio: VirtualPortfolio
    @Published private(set) var positions: [VirtualPosition] = []
    @Published private(set) var openOrders: [VirtualOpenOrder] = []
    @Published private(set) var tradeHistory: [VirtualTrade] = []
    @Published var errorMessage: String?
    @Published private(set) var lastLiquidation: (coin: String, price: Double, timestamp: Date)?

    private let storageKey = "hl_virtual_portfolio"
    private var cancellables = Set<AnyCancellable>()
    private var lastFundingApplyTime: Date?
    
    // MARK: - Init
    
    init() {
        self.portfolio = Self.loadPortfolio()
        self.positions = Self.loadPositions()
        self.openOrders = Self.loadOpenOrders()
        self.tradeHistory = Self.loadTradeHistory()
        recalculatePortfolioEquity()
    }

    // MARK: - Account

    func resetAccount(startingBalance: Double = 10_000) {
        portfolio = VirtualPortfolio(
            startingBalance: startingBalance,
            currentBalance: startingBalance,
            totalPnL: 0,
            winCount: 0,
            lossCount: 0,
            totalTrades: 0,
            peakBalance: startingBalance
        )
        positions = []
        openOrders = []
        tradeHistory = []
        saveAll()
    }

    // MARK: - Order Placement (Leveraged)

    /// Place a virtual market order with leverage.
    func placeMarketOrder(
        coin: String,
        assetID: Int,
        isBuy: Bool,
        size: Double,
        currentPrice: Double,
        leverage: Double = 1,
        marginMode: MarginMode = .cross,
        reduceOnly: Bool = false
    ) -> Bool {
        guard currentPrice > 0, size > 0, leverage >= 1 else {
            errorMessage = "Invalid price, size, or leverage."
            return false
        }

        let notional = currentPrice * size
        
        // Check max leverage against notional
        let maxLeverage = EngineMarginTier.maxLeverage(forNotional: notional)
        guard leverage <= maxLeverage else {
            errorMessage = "Leverage \(formatNum(leverage))x exceeds max \(formatNum(maxLeverage))x for this size."
            return false
        }
        
        let marginNeeded = notional / leverage
        let tier = EngineMarginTier.tier(forNotional: notional)

        // Check balance for opening orders
        if !reduceOnly {
            guard marginNeeded <= portfolio.availableBalance else {
                errorMessage = "Insufficient available margin. Need $\(formatNum(marginNeeded)), have $\(formatNum(portfolio.availableBalance))."
                return false
            }
        }

        // Check reduce-only against existing position
        if reduceOnly {
            guard let pos = positions.first(where: { $0.coin == coin }),
                  abs(pos.size) >= size else {
                errorMessage = "No position to reduce or size exceeds position."
                return false
            }
        }

        let trade = VirtualTrade(
            id: UUID().uuidString,
            coin: coin,
            assetID: assetID,
            isBuy: isBuy,
            price: currentPrice,
            size: size,
            reduceOnly: reduceOnly,
            timestamp: Date(),
            isMarket: true,
            leverage: leverage,
            marginMode: marginMode
        )

        // Update portfolio
        applyTrade(trade, marginNeeded: marginNeeded, tier: tier)
        return true
    }

    /// Place a virtual limit order (pending).
    func placeLimitOrder(
        coin: String,
        assetID: Int,
        isBuy: Bool,
        limitPrice: Double,
        size: Double,
        leverage: Double = 1,
        marginMode: MarginMode = .cross,
        reduceOnly: Bool = false
    ) -> Bool {
        guard limitPrice > 0, size > 0, leverage >= 1 else {
            errorMessage = "Invalid price, size, or leverage."
            return false
        }
        
        let notional = limitPrice * size
        let marginNeeded = notional / leverage
        
        if !reduceOnly {
            guard marginNeeded <= portfolio.availableBalance else {
                errorMessage = "Insufficient available margin for limit order."
                return false
            }
        }

        let order = VirtualOpenOrder(
            id: UUID().uuidString,
            coin: coin,
            assetID: assetID,
            isBuy: isBuy,
            limitPrice: limitPrice,
            size: size,
            reduceOnly: reduceOnly,
            timestamp: Date(),
            reservedMargin: reduceOnly ? 0 : marginNeeded
        )
        openOrders.append(order)

        // Reserve margin for non-reduce-only limit orders
        if !reduceOnly {
            portfolio.usedMargin += marginNeeded
            portfolio.availableBalance -= marginNeeded
        }
        
        saveAll()
        return true
    }

    /// Check and fill limit orders given current market data.
    func checkLimitOrders(currentPrices: [String: Double]) {
        var filled: [VirtualOpenOrder] = []
        var remaining: [VirtualOpenOrder] = []

        for order in openOrders {
            guard let price = currentPrices[order.coin] else {
                remaining.append(order)
                continue
            }

            let shouldFill: Bool
            if order.isBuy {
                shouldFill = price <= order.limitPrice
            } else {
                shouldFill = price >= order.limitPrice
            }

            if shouldFill {
                filled.append(order)
            } else {
                remaining.append(order)
            }
        }

        openOrders = remaining

        for order in filled {
            // Note: do NOT release reserved margin here. The margin was reserved when
            // the limit order was placed, and it now becomes the position's margin.
            // Only cancelOrder releases reserved margin.
            
            let trade = VirtualTrade(
                id: order.id,
                coin: order.coin,
                assetID: order.assetID,
                isBuy: order.isBuy,
                price: order.limitPrice,
                size: order.size,
                reduceOnly: order.reduceOnly,
                timestamp: Date(),
                isMarket: false
            )
            applyTrade(trade, marginNeeded: 0, tier: EngineMarginTier.tier(forNotional: 0))
        }
    }

    /// Cancel an open order.
    func cancelOrder(id: String) {
        if let order = openOrders.first(where: { $0.id == id }), !order.reduceOnly {
            // Return exactly the margin that was reserved when the order was placed.
            let reservedMargin = order.reservedMargin
            portfolio.usedMargin -= reservedMargin
            portfolio.availableBalance += reservedMargin
            // Clamp to guard against drift from rounding or legacy orders.
            portfolio.usedMargin = max(0, portfolio.usedMargin)
            portfolio.availableBalance = min(portfolio.totalEquity, portfolio.availableBalance)
        }
        openOrders.removeAll { $0.id == id }
        recalculatePortfolioEquity()
        saveAll()
    }

    /// Close a position with a market order.
    func closePosition(coin: String, currentPrice: Double) -> Bool {
        guard let pos = positions.first(where: { $0.coin == coin }),
              abs(pos.size) > 0 else {
            errorMessage = "No position to close."
            return false
        }
        let closeBuy = pos.size < 0
        return placeMarketOrder(
            coin: coin,
            assetID: pos.assetID,
            isBuy: closeBuy,
            size: abs(pos.size),
            currentPrice: currentPrice,
            leverage: pos.leverage,
            marginMode: pos.marginMode,
            reduceOnly: true
        )
    }
    
    // MARK: - Stop Loss / Take Profit
    
    func setStopLoss(coin: String, price: Double) -> Bool {
        guard let index = positions.firstIndex(where: { $0.coin == coin }) else {
            errorMessage = "No position to set stop loss."
            return false
        }
        positions[index].stopLossPrice = price
        saveAll()
        return true
    }
    
    func setTakeProfit(coin: String, price: Double) -> Bool {
        guard let index = positions.firstIndex(where: { $0.coin == coin }) else {
            errorMessage = "No position to set take profit."
            return false
        }
        positions[index].takeProfitPrice = price
        saveAll()
        return true
    }
    
    /// Check stop loss and take profit triggers against current prices.
    func checkStopLossTakeProfit(currentPrices: [String: Double]) {
        for (index, pos) in positions.enumerated() {
            guard let currentPrice = currentPrices[pos.coin] else { continue }
            
            // Stop Loss
            if let sl = pos.stopLossPrice {
                let triggered = pos.isLong ? currentPrice <= sl : currentPrice >= sl
                if triggered {
                    // Close position via market order
                    _ = closePosition(coin: pos.coin, currentPrice: currentPrice)
                    // Note: closePosition modifies positions array, so we break to avoid index issues
                    // In a real implementation, collect and process after loop
                    break
                }
            }
            
            // Take Profit
            if let tp = pos.takeProfitPrice {
                let triggered = pos.isLong ? currentPrice >= tp : currentPrice <= tp
                if triggered {
                    _ = closePosition(coin: pos.coin, currentPrice: currentPrice)
                    break
                }
            }
        }
    }

    // MARK: - Liquidation
    
    func checkLiquidations(currentPrices: [String: Double]) {
        for (index, pos) in positions.enumerated() {
            guard let price = currentPrices[pos.coin],
                  let liqPrice = pos.liquidationPrice else { continue }
            
            let isLiquidated = pos.isLong
                ? price <= liqPrice
                : price >= liqPrice
            
            if isLiquidated {
                executeLiquidation(position: pos, atPrice: price, index: index)
                break // Array modified, process one at a time
            }
        }
    }
    
    private func executeLiquidation(position: VirtualPosition, atPrice: Double, index: Int) {
        // Mark as liquidated trade
        let trade = VirtualTrade(
            id: UUID().uuidString,
            coin: position.coin,
            assetID: position.assetID,
            isBuy: position.isLong ? false : true, // Close direction
            price: atPrice,
            size: abs(position.size),
            reduceOnly: true,
            timestamp: Date(),
            isMarket: true,
            realizedPnL: nil,
            isLiquidated: true,
            leverage: position.leverage,
            marginMode: position.marginMode
        )
        
        // Liquidation: lose the margin used
        portfolio.usedMargin -= position.marginUsed
        portfolio.usedMargin = max(0, portfolio.usedMargin)
        portfolio.liquidationCount += 1
        portfolio.currentLossStreak += 1
        portfolio.currentWinStreak = 0
        portfolio.longestLossStreak = max(portfolio.longestLossStreak, portfolio.currentLossStreak)
        
        lastLiquidation = (coin: position.coin, price: atPrice, timestamp: Date())
        
        positions.remove(at: index)
        tradeHistory.insert(trade, at: 0)
        portfolio.totalTrades += 1
        
        recalculatePortfolioEquity()
        saveAll()
    }
    
    // MARK: - Funding Rate Simulation
    
    /// Apply funding rates to all positions (called periodically, e.g., every 8 hours sim time)
    func applyFundingRates(rates: [String: Double]) {
        var totalFundingImpact: Double = 0
        
        for (index, pos) in positions.enumerated() {
            guard let rate = rates[pos.coin] else { continue }
            let notional = abs(pos.size) * (pos.entryPrice ?? 0)
            guard notional > 0 else { continue }
            
            // Funding rate impact: positive rate = long pays short
            let funding = notional * rate
            positions[index].fundingCostAccrued += funding
            
            // Long pays if rate > 0, receives if rate < 0
            // Short pays if rate < 0, receives if rate > 0
            if pos.isLong {
                totalFundingImpact -= funding
            } else {
                totalFundingImpact += funding
            }
        }
        
        // Adjust total equity
        if totalFundingImpact > 0 {
            portfolio.totalFundingReceived += totalFundingImpact
        } else {
            portfolio.totalFundingPaid += abs(totalFundingImpact)
        }
        portfolio.totalEquity += totalFundingImpact
        portfolio.availableBalance = max(0, portfolio.totalEquity - portfolio.usedMargin)
        
        recalculatePortfolioEquity()
        saveAll()
    }
    
    /// Apply funding rates at most once per 60 seconds (accelerated for education).
    /// Real Hyperliquid settles every 8h; this makes the concept observable in minutes.
    func applyFundingIfDue(rates: [String: Double]) {
        let now = Date()
        guard !positions.isEmpty else { return }
        if let last = lastFundingApplyTime, now.timeIntervalSince(last) < 60 { return }
        lastFundingApplyTime = now
        applyFundingRates(rates: rates)
    }

    // MARK: - Position Queries

    func position(for coin: String) -> VirtualPosition? {
        positions.first { $0.coin == coin }
    }

    func unrealizedPnL(for coin: String, currentPrice: Double) -> Double? {
        guard let pos = positions.first(where: { $0.coin == coin }),
              abs(pos.size) > 0,
              let entry = pos.entryPrice
        else { return nil }
        let direction = pos.size > 0 ? 1.0 : -1.0
        return direction * (currentPrice - entry) * abs(pos.size) - pos.fundingCostAccrued
    }

    func totalUnrealizedPnL(currentPrices: [String: Double]) -> Double {
        positions.reduce(0) { total, pos in
            guard abs(pos.size) > 0,
                  let entry = pos.entryPrice,
                  let price = currentPrices[pos.coin]
            else { return total }
            let direction = pos.size > 0 ? 1.0 : -1.0
            return total + direction * (price - entry) * abs(pos.size) - pos.fundingCostAccrued
        }
    }
    
    /// Recalculate liquidation prices for all positions
    func recalculateLiquidationPrices() {
        for index in positions.indices {
            let pos = positions[index]
            guard let entry = pos.entryPrice else { continue }
            let notional = abs(pos.size) * entry
            let tier = EngineMarginTier.tier(forNotional: notional)
            let maintenanceMargin = notional * tier.maintenanceMarginRate
            let initialMargin = pos.marginUsed // Or notional / pos.leverage
            
            let liqPrice: Double
            if pos.isLong {
                liqPrice = entry - (initialMargin - maintenanceMargin) / abs(pos.size)
            } else {
                liqPrice = entry + (initialMargin - maintenanceMargin) / abs(pos.size)
            }
            
            positions[index].liquidationPrice = liqPrice
        }
    }
    
    /// Recalculate total equity from positions + balance
    func recalculatePortfolioEquity() {
        // Ensure equity is always >= available + used (accounting for rounding)
        portfolio.totalEquity = max(portfolio.totalEquity, portfolio.availableBalance + portfolio.usedMargin)
        
        // Update peak balance and drawdown
        if portfolio.totalEquity > portfolio.peakBalance {
            portfolio.peakBalance = portfolio.totalEquity
        }
        let dd = (portfolio.peakBalance - portfolio.totalEquity) / portfolio.peakBalance * 100
        portfolio.maxDrawdownPercent = max(portfolio.maxDrawdownPercent, dd)
    }

    // MARK: - Statistics

    var winRate: Double {
        let total = portfolio.winCount + portfolio.lossCount
        guard total > 0 else { return 0 }
        return Double(portfolio.winCount) / Double(total)
    }
    
    var totalRealizedPnL: Double {
        tradeHistory.reduce(0) { sum, trade in
            sum + (trade.realizedPnL ?? 0)
        }
    }

    // MARK: - Internal: Apply Trade

    private func applyTrade(_ trade: VirtualTrade, marginNeeded: Double, tier: EngineMarginTier) {
        // Update or create position
        if let index = positions.firstIndex(where: { $0.coin == trade.coin }) {
            var pos = positions[index]
            let tradeDirection = trade.isBuy ? 1.0 : -1.0

            if trade.reduceOnly {
                // Reducing position
                let newSize = pos.size + tradeDirection * trade.size
                if abs(newSize) < 1e-10 {
                    // Position fully closed
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price) - pos.fundingCostAccrued
                    updatePortfolioAfterClose(pnl: pnl, trade: trade, pos: pos, fullyClosed: true)
                    positions.remove(at: index)
                } else {
                    // Partial close
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price, partialSize: trade.size) - (pos.fundingCostAccrued * trade.size / abs(pos.size))
                    portfolio.currentBalance += pnl
                    portfolio.totalEquity += pnl
                    portfolio.totalPnL += pnl
                    if trade.size >= abs(pos.size) {
                        portfolio.winCount += 1
                    }
                    pos.size = newSize
                    positions[index] = pos
                    // Recalculate margin and liq price
                    recalculatePositionMargin(index: index)
                }
            } else {
                // Adding to position or flipping
                let oldNotional = abs(pos.size) * (pos.entryPrice ?? trade.price)
                let newNotional = trade.size * trade.price
                let totalSize = pos.size + tradeDirection * trade.size

                if abs(totalSize) < 1e-10 {
                    // Flipped to zero
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price) - pos.fundingCostAccrued
                    updatePortfolioAfterClose(pnl: pnl, trade: trade, pos: pos, fullyClosed: true)
                    positions.remove(at: index)
                } else if (pos.size > 0 && totalSize < 0) || (pos.size < 0 && totalSize > 0) {
                    // Position flipped direction
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price) - pos.fundingCostAccrued
                    portfolio.currentBalance += pnl
                    portfolio.totalEquity += pnl
                    portfolio.totalPnL += pnl
                    let remainingSize = abs(totalSize)
                    pos.size = totalSize > 0 ? remainingSize : -remainingSize
                    pos.entryPrice = trade.price
                    pos.fundingCostAccrued = 0 // Reset for new direction
                    pos.marginUsed = marginNeeded
                    positions[index] = pos
                    recalculatePositionMargin(index: index)
                } else {
                    // Same direction - average entry
                    let avgEntry = (oldNotional + newNotional) / (abs(pos.size) + trade.size)
                    pos.entryPrice = avgEntry
                    pos.size = totalSize
                    pos.marginUsed += marginNeeded
                    pos.leverage = trade.leverage
                    pos.marginMode = trade.marginMode
                    positions[index] = pos
                    recalculatePositionMargin(index: index)
                }
            }
        } else {
            // New position
            if !trade.reduceOnly {
                let direction: Double = trade.isBuy ? 1.0 : -1.0
                let pos = VirtualPosition(
                    coin: trade.coin,
                    assetID: trade.assetID,
                    size: direction * trade.size,
                    entryPrice: trade.price,
                    timestamp: Date(),
                    leverage: trade.leverage,
                    marginMode: trade.marginMode,
                    liquidationPrice: nil,
                    marginUsed: marginNeeded,
                    unrealizedPnL: nil,
                    fundingCostAccrued: 0,
                    stopLossPrice: nil,
                    takeProfitPrice: nil
                )
                positions.append(pos)
                
                // Deduct margin from available balance
                portfolio.usedMargin += marginNeeded
                portfolio.availableBalance -= marginNeeded
                portfolio.maxLeverageUsed = max(portfolio.maxLeverageUsed, trade.leverage)
            }
        }

        tradeHistory.insert(trade, at: 0)
        portfolio.totalTrades += 1
        errorMessage = nil
        
        // Recalculate liquidation prices for all positions
        recalculateLiquidationPrices()
        recalculatePortfolioEquity()
        saveAll()
    }
    
    private func recalculatePositionMargin(index: Int) {
        var pos = positions[index]
        guard let entry = pos.entryPrice else { return }
        let notional = abs(pos.size) * entry
        let tier = EngineMarginTier.tier(forNotional: notional)
        pos.marginUsed = notional * tier.initialMarginRate
        positions[index] = pos
    }
    
    private func updatePortfolioAfterClose(pnl: Double, trade: VirtualTrade, pos: VirtualPosition, fullyClosed: Bool) {
        if pnl >= 0 {
            portfolio.winCount += 1
            portfolio.currentWinStreak += 1
            portfolio.currentLossStreak = 0
            portfolio.longestWinStreak = max(portfolio.longestWinStreak, portfolio.currentWinStreak)
            portfolio.totalWinPnL += pnl
        } else {
            portfolio.lossCount += 1
            portfolio.currentLossStreak += 1
            portfolio.currentWinStreak = 0
            portfolio.longestLossStreak = max(portfolio.longestLossStreak, portfolio.currentLossStreak)
            portfolio.totalLossPnL += abs(pnl)
        }
        portfolio.currentBalance += pnl
        portfolio.totalPnL += pnl
        portfolio.totalEquity += pnl
        
        // Return freed margin
        portfolio.usedMargin -= pos.marginUsed
        portfolio.usedMargin = max(0, portfolio.usedMargin)
        portfolio.availableBalance = max(0, portfolio.totalEquity - portfolio.usedMargin)
    }

    private func calculatePnL(pos: VirtualPosition, exitPrice: Double, partialSize: Double? = nil) -> Double {
        guard let entry = pos.entryPrice else { return 0 }
        let size = partialSize ?? abs(pos.size)
        let direction = pos.size > 0 ? 1.0 : -1.0
        return direction * (exitPrice - entry) * size
    }

    // MARK: - Persistence

    private func saveAll() {
        savePortfolio()
        savePositions()
        saveOpenOrders()
        saveTradeHistory()
    }

    private func savePortfolio() {
        if let data = try? JSONEncoder().encode(portfolio) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func savePositions() {
        if let data = try? JSONEncoder().encode(positions) {
            UserDefaults.standard.set(data, forKey: storageKey + "_positions")
        }
    }

    private func saveOpenOrders() {
        if let data = try? JSONEncoder().encode(openOrders) {
            UserDefaults.standard.set(data, forKey: storageKey + "_orders")
        }
    }

    private func saveTradeHistory() {
        let toSave = Array(tradeHistory.prefix(500))
        if let data = try? JSONEncoder().encode(toSave) {
            UserDefaults.standard.set(data, forKey: storageKey + "_history")
        }
    }

    private static func loadPortfolio() -> VirtualPortfolio {
        guard let data = UserDefaults.standard.data(forKey: "hl_virtual_portfolio"),
              let p = try? JSONDecoder().decode(VirtualPortfolio.self, from: data)
        else { return VirtualPortfolio(
            startingBalance: 10_000,
            currentBalance: 10_000,
            totalPnL: 0, winCount: 0, lossCount: 0, totalTrades: 0
        ) }
        return p
    }

    private static func loadPositions() -> [VirtualPosition] {
        guard let data = UserDefaults.standard.data(forKey: "hl_virtual_portfolio_positions")
        else { return [] }
        return (try? JSONDecoder().decode([VirtualPosition].self, from: data)) ?? []
    }

    private static func loadOpenOrders() -> [VirtualOpenOrder] {
        guard let data = UserDefaults.standard.data(forKey: "hl_virtual_portfolio_orders")
        else { return [] }
        return (try? JSONDecoder().decode([VirtualOpenOrder].self, from: data)) ?? []
    }

    private static func loadTradeHistory() -> [VirtualTrade] {
        guard let data = UserDefaults.standard.data(forKey: "hl_virtual_portfolio_history")
        else { return [] }
        return (try? JSONDecoder().decode([VirtualTrade].self, from: data)) ?? []
    }

    private func formatNum(_ v: Double) -> String {
        v.formatted(.number.precision(.fractionLength(2)))
    }
}
