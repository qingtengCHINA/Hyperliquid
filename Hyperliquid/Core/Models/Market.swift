//
//  Market.swift
//  Hyperliquid
//
//  Lightweight market models backed by the public `info` endpoint.
//  `coin` is always the official Hyperliquid API coin/subscription key.
//  `displayName` is the reader-facing pair name shown in the UI.
//

import Foundation

/// A tradable market surfaced by Hyperliquid metadata.
nonisolated struct PerpMarket: Identifiable, Hashable {
    /// Official API coin, e.g. "BTC", "PURR/USDC", or "@1".
    let coin: String
    /// Reader-facing symbol/pair name.
    let displayName: String
    /// Base asset symbol used for icons and search.
    let baseSymbol: String
    /// Quote asset symbol when known.
    let quoteSymbol: String?
    /// Market family from the official metadata endpoint.
    let kind: MarketKind
    /// Hyperliquid asset id: perp index in `meta.universe`; spot index in `spotMeta.universe`.
    let assetID: Int
    /// Max leverage allowed by the exchange.
    let maxLeverage: Int
    /// Decimal places used for size.
    let szDecimals: Int
    /// Official margin table id from perp metadata.
    let marginTableID: Int?
    /// Official per-asset margin tiers, sorted by lower notional bound.
    let marginTiers: [MarginTier]
    /// Whether the official metadata marks this market delisted.
    let isDelisted: Bool
    /// Whether a spot pair is canonical in spot metadata.
    let isCanonical: Bool?
    /// Official asset category from the `perpConciseAnnotations` endpoint
    /// (e.g. indices, ai, other). Defaults to `.crypto` when no annotation exists.
    let category: PerpCategory

    // Live context (filled from `metaAndAssetCtxs`).
    var markPrice: Double?
    var midPrice: Double?
    var prevDayPrice: Double?
    var openInterest: Double?
    var dayVolume: Double?
    var funding: Double?
    var priceMove: PriceMove = .unchanged

    var id: String { "\(kind.rawValue):\(coin)" }

    var pairName: String {
        if displayName.contains("/") || displayName.contains("-") || displayName.hasPrefix("@") {
            return displayName
        }
        return "\(displayName)-USDC"
    }

    var isPerp: Bool { kind == .perp }
    var isSpot: Bool { kind == .spot }

    func marginTier(forNotional notional: Double) -> MarginTier? {
        marginTiers
            .sorted { $0.lowerBound < $1.lowerBound }
            .last { notional >= $0.lowerBound }
    }

    func initialMarginRate(forNotional notional: Double) -> Double? {
        guard let maxLeverage = marginTier(forNotional: notional)?.maxLeverage,
              maxLeverage > 0
        else { return nil }
        return 1 / Double(maxLeverage)
    }

    func maintenanceMarginRate(forNotional notional: Double) -> Double? {
        guard let initialMarginRate = initialMarginRate(forNotional: notional) else { return nil }
        return initialMarginRate / 2
    }

    func maintenanceMargin(forNotional notional: Double) -> Double? {
        guard notional > 0 else { return 0 }
        let sortedTiers = marginTiers.sorted { $0.lowerBound < $1.lowerBound }
        guard let tierIndex = sortedTiers.lastIndex(where: { notional >= $0.lowerBound }) else {
            return maintenanceMarginRate(forNotional: notional).map { notional * $0 }
        }

        let tier = sortedTiers[tierIndex]
        let rate = 1 / Double(tier.maxLeverage) / 2
        let deduction = sortedTiers.prefix(tierIndex + 1).enumerated().reduce(0.0) { partial, item in
            let index = item.offset
            let current = item.element
            guard index > 0 else { return partial }
            let previous = sortedTiers[index - 1]
            let previousRate = 1 / Double(previous.maxLeverage) / 2
            let currentRate = 1 / Double(current.maxLeverage) / 2
            return partial + current.lowerBound * (currentRate - previousRate)
        }
        return max(0, notional * rate - deduction)
    }

    /// 24h change as a fraction (e.g. 0.042 == +4.2%).
    var dayChangeFraction: Double? {
        guard let mark = markPrice, let prev = prevDayPrice, prev > 0 else { return nil }
        return (mark - prev) / prev
    }
}

nonisolated struct MarginTier: Hashable {
    let lowerBound: Double
    let maxLeverage: Int
}

nonisolated enum MarketKind: String, Hashable {
    case perp
    case spot

    var title: String {
        switch self {
        case .perp: return "合约"
        case .spot: return "现货"
        }
    }
}

/// Asset classification from the official `perpConciseAnnotations` endpoint.
/// Drives the Markets category tabs instead of a hardcoded symbol list.
nonisolated enum PerpCategory: String, Hashable, CaseIterable {
    case crypto
    case indices
    case ai
    case tradFi
    case other

    /// Parse a raw category string from the API into a stable enum case.
    init(rawAPIValue: String?) {
        guard let raw = rawAPIValue?.lowercased() else { self = .crypto; return }
        switch raw {
        case "indices", "index": self = .indices
        case "ai": self = .ai
        case "tradfi", "traditional", "stocks", "equities", "forex", "fx":
            self = .tradFi
        case "other": self = .other
        default: self = .other
        }
    }

    var title: String {
        switch self {
        case .crypto: return "加密货币"
        case .indices: return "指数"
        case .ai: return "AI"
        case .tradFi: return "传统金融"
        case .other: return "其他"
        }
    }

    var systemImage: String {
        switch self {
        case .crypto: return "bitcoinsign.circle.fill"
        case .indices: return "chart.bar.fill"
        case .ai: return "cpu.fill"
        case .tradFi: return "building.columns.fill"
        case .other: return "square.grid.2x2.fill"
        }
    }
}

nonisolated enum PriceMove: Hashable {
    case up
    case down
    case unchanged
}

/// One level of an order book.
nonisolated struct BookLevel: Hashable {
    let price: Double
    let size: Double
    let orderCount: Int
}

/// Top-of-book snapshot for a coin.
nonisolated struct OrderBook: Hashable {
    let coin: String
    let bids: [BookLevel]
    let asks: [BookLevel]

    var spread: Double? {
        guard let bestBid = bids.first?.price, let bestAsk = asks.first?.price else { return nil }
        return bestAsk - bestBid
    }
}

nonisolated enum CandleInterval: String, CaseIterable, Identifiable {
    case oneMinute = "1m"
    case fiveMinutes = "5m"
    case fifteenMinutes = "15m"
    case oneHour = "1h"
    case oneDay = "1d"

    var id: String { rawValue }

    var title: String { rawValue }

    var defaultLookbackMilliseconds: Int64 {
        switch self {
        case .oneMinute: return 60 * 60 * 1_000
        case .fiveMinutes: return 6 * 60 * 60 * 1_000
        case .fifteenMinutes: return 24 * 60 * 60 * 1_000
        case .oneHour: return 7 * 24 * 60 * 60 * 1_000
        case .oneDay: return 90 * 24 * 60 * 60 * 1_000
        }
    }
}

nonisolated struct Candle: Identifiable, Hashable {
    let startTime: Int64
    let endTime: Int64
    let coin: String
    let interval: CandleInterval
    let open: Double
    let close: Double
    let high: Double
    let low: Double
    let volume: Double
    let tradeCount: Int

    var id: Int64 { startTime }
    var date: Date { Date(timeIntervalSince1970: TimeInterval(startTime) / 1_000) }
    var isUp: Bool { close >= open }
}

nonisolated struct RecentTrade: Identifiable, Hashable {
    let time: Int64
    let tradeID: Int64?
    let coin: String
    let side: TradeSide
    let price: Double
    let size: Double

    var id: String { "\(time)-\(tradeID ?? 0)-\(side.rawValue)-\(price)-\(size)" }
    var date: Date { Date(timeIntervalSince1970: TimeInterval(time) / 1_000) }
}

nonisolated enum TradeSide: String, Hashable {
    case buy = "B"
    case sell = "A"
    case unknown

    var title: String {
        switch self {
        case .buy: return "Buy"
        case .sell: return "Sell"
        case .unknown: return "Trade"
        }
    }
}
