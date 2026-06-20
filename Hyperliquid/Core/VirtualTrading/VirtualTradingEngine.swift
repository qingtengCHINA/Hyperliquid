//
//  VirtualTradingEngine.swift
//  HyperExchange
//
//  Local virtual trading engine. No real money, no wallet, no signing.
//  Matches orders against live Hyperliquid market data for educational use.
//

import Foundation
import Combine

/// Persisted virtual trading portfolio.
@MainActor
final class VirtualTradingEngine: ObservableObject {
    // MARK: - Published state
    @Published private(set) var portfolio: VirtualPortfolio
    @Published private(set) var positions: [VirtualPosition] = []
    @Published private(set) var openOrders: [VirtualOpenOrder] = []
    @Published private(set) var tradeHistory: [VirtualTrade] = []
    @Published var errorMessage: String?

    private let storageKey = "hl_virtual_portfolio"
    private var cancellables = Set<AnyCancellable>()

    init() {
        self.portfolio = Self.loadPortfolio()
        self.positions = Self.loadPositions()
        self.openOrders = Self.loadOpenOrders()
        self.tradeHistory = Self.loadTradeHistory()
    }

    // MARK: - Account

    func resetAccount(startingBalance: Double = 10_000) {
        portfolio = VirtualPortfolio(
            startingBalance: startingBalance,
            currentBalance: startingBalance,
            totalPnL: 0,
            winCount: 0,
            lossCount: 0,
            totalTrades: 0
        )
        positions = []
        openOrders = []
        tradeHistory = []
        saveAll()
    }

    // MARK: - Order Placement

    /// Place a virtual market order.
    func placeMarketOrder(
        coin: String,
        assetID: Int,
        isBuy: Bool,
        size: Double,
        currentPrice: Double,
        reduceOnly: Bool = false
    ) -> Bool {
        guard currentPrice > 0, size > 0 else {
            errorMessage = "Invalid price or size."
            return false
        }

        let notional = currentPrice * size

        // Check balance for opening orders
        if !reduceOnly {
            guard notional <= portfolio.currentBalance else {
                errorMessage = "Insufficient virtual balance. Need $\(formatNum(notional)), have $\(formatNum(portfolio.currentBalance))."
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
            isMarket: true
        )

        // Update portfolio
        applyTrade(trade)
        return true
    }

    /// Place a virtual limit order (pending).
    func placeLimitOrder(
        coin: String,
        assetID: Int,
        isBuy: Bool,
        limitPrice: Double,
        size: Double,
        reduceOnly: Bool = false
    ) -> Bool {
        guard limitPrice > 0, size > 0 else {
            errorMessage = "Invalid price or size."
            return false
        }

        let order = VirtualOpenOrder(
            id: UUID().uuidString,
            coin: coin,
            assetID: assetID,
            isBuy: isBuy,
            limitPrice: limitPrice,
            size: size,
            reduceOnly: reduceOnly,
            timestamp: Date()
        )
        openOrders.append(order)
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
            applyTrade(trade)
        }
    }

    /// Cancel an open order.
    func cancelOrder(id: String) {
        openOrders.removeAll { $0.id == id }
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
            reduceOnly: true
        )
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
        return direction * (currentPrice - entry) * abs(pos.size)
    }

    func totalUnrealizedPnL(currentPrices: [String: Double]) -> Double {
        positions.reduce(0) { total, pos in
            guard abs(pos.size) > 0,
                  let entry = pos.entryPrice,
                  let price = currentPrices[pos.coin]
            else { return total }
            let direction = pos.size > 0 ? 1.0 : -1.0
            return total + direction * (price - entry) * abs(pos.size)
        }
    }

    // MARK: - Statistics

    var winRate: Double {
        let total = portfolio.winCount + portfolio.lossCount
        guard total > 0 else { return 0 }
        return Double(portfolio.winCount) / Double(total)
    }

    // MARK: - Internal

    private func applyTrade(_ trade: VirtualTrade) {
        // Update or create position
        if let index = positions.firstIndex(where: { $0.coin == trade.coin }) {
            var pos = positions[index]
            let tradeDirection = trade.isBuy ? 1.0 : -1.0

            if trade.reduceOnly {
                // Reducing position
                let newSize = pos.size + tradeDirection * trade.size
                if abs(newSize) < 1e-10 {
                    // Position closed
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price)
                    if pnl >= 0 {
                        portfolio.winCount += 1
                    } else {
                        portfolio.lossCount += 1
                    }
                    portfolio.currentBalance += pnl
                    portfolio.totalPnL += pnl
                    positions.remove(at: index)
                } else {
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price, partialSize: trade.size)
                    portfolio.currentBalance += pnl
                    portfolio.totalPnL += pnl
                    if trade.size >= abs(pos.size) {
                        portfolio.winCount += 1
                    }
                    pos.size = newSize
                    positions[index] = pos
                }
            } else {
                // Adding to position (same direction) or flipping
                let oldNotional = abs(pos.size) * (pos.entryPrice ?? trade.price)
                let newNotional = trade.size * trade.price
                let totalSize = pos.size + tradeDirection * trade.size

                if abs(totalSize) < 1e-10 {
                    // Flipped to zero
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price)
                    portfolio.currentBalance += pnl
                    portfolio.totalPnL += pnl
                    positions.remove(at: index)
                } else if (pos.size > 0 && totalSize < 0) || (pos.size < 0 && totalSize > 0) {
                    // Position flipped direction
                    let pnl = calculatePnL(pos: pos, exitPrice: trade.price)
                    portfolio.currentBalance += pnl
                    portfolio.totalPnL += pnl
                    let remainingSize = abs(totalSize)
                    pos.size = totalSize > 0 ? remainingSize : -remainingSize
                    pos.entryPrice = trade.price
                    positions[index] = pos
                } else {
                    // Same direction - average entry
                    let avgEntry = (oldNotional + newNotional) / (abs(pos.size) + trade.size)
                    pos.entryPrice = avgEntry
                    pos.size = totalSize
                    positions[index] = pos
                }

                portfolio.currentBalance -= trade.size * trade.price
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
                    timestamp: Date()
                )
                positions.append(pos)
                portfolio.currentBalance -= trade.size * trade.price
            }
        }

        tradeHistory.insert(trade, at: 0)
        portfolio.totalTrades += 1
        errorMessage = nil
        saveAll()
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
        // Keep last 500 trades
        let toSave = Array(tradeHistory.prefix(500))
        if let data = try? JSONEncoder().encode(toSave) {
            UserDefaults.standard.set(data, forKey: storageKey + "_history")
        }
    }

    private static func loadPortfolio() -> VirtualPortfolio {
        guard let data = UserDefaults.standard.data(forKey: "hl_virtual_portfolio"),
              let p = try? JSONDecoder().decode(VirtualPortfolio.self, from: data)
        else { return VirtualPortfolio(startingBalance: 10_000, currentBalance: 10_000, totalPnL: 0, winCount: 0, lossCount: 0, totalTrades: 0) }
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
