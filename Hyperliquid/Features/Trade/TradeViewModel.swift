//
//  TradeViewModel.swift
//  HyperExchange
//
//  Virtual trading order ticket. No real money, no wallet signing.
//  Uses VirtualTradingEngine to simulate orders against live market data.
//

import Foundation
import Combine

@MainActor
final class TradeViewModel: ObservableObject {
    @Published private(set) var phase: LoadPhase<[PerpMarket]> = .idle
    @Published var selectedCoin: String = ""
    @Published var side: OrderTicketSide = .buy
    @Published var orderKind: OrderTicketKind = .limit
    @Published var priceText: String = ""
    @Published var triggerPriceText: String = ""
    @Published var sizeText: String = ""
    @Published var slippageText: String = "1.0"
    @Published var reduceOnly = false
    @Published var leverage: Double = 5
    @Published var marginMode: MarginMode = .cross
    @Published var selectedInterval: CandleInterval = .fiveMinutes
    @Published private(set) var orderBook: OrderBook?
    @Published private(set) var bookStatus: LiveMarketStatus = .offline
    @Published private(set) var candles: [Candle] = []
    @Published private(set) var candleStatus: LiveMarketStatus = .offline
    @Published private(set) var isSubmitting = false
    @Published private(set) var submissionMessage: String?

    private let info: any HyperliquidInfoProviding
    private let webSocket: any HyperliquidWebSocketProviding
    private var bookTask: Task<Void, Never>?
    private var candleTask: Task<Void, Never>?

    init(
        info: any HyperliquidInfoProviding = InfoService(),
        webSocket: any HyperliquidWebSocketProviding = HyperliquidWebSocket(),
        initialMarkets: [PerpMarket] = []
    ) {
        self.info = info
        self.webSocket = webSocket
        if !initialMarkets.isEmpty {
            phase = .loaded(initialMarkets)
            selectedCoin = initialMarkets[0].coin
        }
    }

    deinit {
        bookTask?.cancel()
        candleTask?.cancel()
        webSocket.disconnect()
    }

    /// Market max leverage, clamped to at least 1.
    var maxLeverageForSelectedMarket: Double {
        max(1, Double(selectedMarket?.maxLeverage ?? 50))
    }

    /// Estimated initial margin for the current ticket (USDC notional / leverage).
    var estimatedMargin: Double? {
        guard let notional, notional > 0, leverage >= 1 else { return nil }
        return notional / leverage
    }

    var sortedMarkets: [PerpMarket] {
        guard case .loaded(let markets) = phase else { return [] }
        return markets.sorted { ($0.dayVolume ?? 0) > ($1.dayVolume ?? 0) }
    }

    var selectedMarket: PerpMarket? {
        sortedMarkets.first { $0.coin == selectedCoin } ?? sortedMarkets.first
    }

    var parsedLimitPrice: Double? {
        parseDecimal(priceText)
    }

    var parsedTriggerPrice: Double? {
        parseDecimal(triggerPriceText)
    }

    var parsedSize: Double? {
        parseDecimal(sizeText)
    }

    var parsedSlippagePercent: Double? {
        parseDecimal(slippageText)
    }

    var effectivePrice: Double? {
        switch orderKind {
        case .limit:
            return parsedLimitPrice
        case .market:
            guard let selectedMarket, let slippage = parsedSlippagePercent, slippage >= 0 else { return nil }
            let multiplier = side == .buy ? 1 + slippage / 100 : 1 - slippage / 100
            return (selectedMarket.markPrice ?? 0) * multiplier
        case .takeProfit, .stopLoss:
            return parsedTriggerPrice
        }
    }

    /// Order value in USDC — the user enters the USDC amount they want to trade.
    var notional: Double? {
        parsedSize
    }

    /// Base-asset size (e.g. BTC) derived from the entered USDC amount and price.
    /// This is what the engine actually books against live market data.
    var baseSize: Double? {
        guard let usdc = parsedSize, usdc > 0,
              let price = effectivePrice, price > 0 else { return nil }
        return usdc / price
    }

    var validationIssue: String? {
        guard selectedMarket != nil else { return "Choose a market." }

        switch orderKind {
        case .limit:
            guard let usdc = parsedSize, usdc > 0 else { return "Enter an order amount greater than 0." }
            guard let price = parsedLimitPrice, price > 0 else {
                return "Enter a limit price greater than 0."
            }
        case .market:
            guard let usdc = parsedSize, usdc > 0 else { return "Enter an order amount greater than 0." }
            guard selectedMarket?.markPrice != nil else {
                return "Market orders need a live mark price."
            }
        case .takeProfit, .stopLoss:
            // SL/TP attach to an open position — only a trigger price is required.
            guard let triggerPrice = parsedTriggerPrice, triggerPrice > 0 else {
                return "Enter a trigger price greater than 0."
            }
        }

        return nil
    }

    func load() async {
        if case .loading = phase { return }
        phase = .loading
        do {
            let markets = try await info.fetchPerpMarkets()
            phase = .loaded(markets)
            if selectedCoin.isEmpty, let first = sortedMarkets.first {
                selectedCoin = first.coin
                prefillLimitPrice(force: true)
            }
            clampLeverageToMarket()
            await reloadOrderBook()
            await reloadCandles()
        } catch is CancellationError {
            phase = .idle
        } catch let error as URLError where error.code == .cancelled {
            phase = .idle
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func selectedMarketDidChange() {
        prefillLimitPrice()
        clampLeverageToMarket()
        Task {
            await reloadOrderBook()
            await reloadCandles()
        }
    }

    func setInterval(_ interval: CandleInterval) {
        guard selectedInterval != interval else { return }
        selectedInterval = interval
        Task { await reloadCandles() }
    }

    func clampLeverageToMarket() {
        let maxLev = maxLeverageForSelectedMarket
        if leverage > maxLev { leverage = maxLev }
        if leverage < 1 { leverage = 1 }
    }

    func reloadOrderBook() async {
        guard let selectedMarket else { return }
        bookStatus = .connecting
        do {
            orderBook = try await info.fetchOrderBook(coin: selectedMarket.coin)
            startOrderBookFeed(coin: selectedMarket.coin)
        } catch {
            bookStatus = .offline
        }
    }

    func reloadCandles() async {
        guard let selectedMarket else { return }
        candleTask?.cancel()
        candleStatus = .connecting
        do {
            let loaded = try await info.fetchCandles(coin: selectedMarket.coin, interval: selectedInterval)
            guard !Task.isCancelled else { return }
            candles = loaded
            candleStatus = .live
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            candleStatus = .offline
        }
    }

    func prefillLimitPrice(force: Bool = false) {
        guard force || priceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let price = selectedMarket?.markPrice else { return }
        priceText = formatInputPrice(price)
    }

    func submitVirtual(engine: VirtualTradingEngine) {
        submissionMessage = nil
        guard validationIssue == nil, let selectedMarket else {
            submissionMessage = validationIssue ?? "Complete the order ticket first."
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        switch orderKind {
        case .market:
            guard let size = baseSize else {
                submissionMessage = "Enter an order amount greater than 0."
                return
            }
            guard let price = selectedMarket.markPrice ?? selectedMarket.midPrice else {
                submissionMessage = "No live price available."
                return
            }
            let ok = engine.placeMarketOrder(
                coin: selectedMarket.coin,
                assetID: selectedMarket.assetID,
                isBuy: side == .buy,
                size: size,
                currentPrice: price,
                leverage: leverage,
                marginMode: marginMode,
                reduceOnly: reduceOnly
            )
            if ok {
                submissionMessage = "Virtual \(side.title) \(String(format: "%.0f", leverage))x \(marginMode.title) @ \(price.formatted(.number.precision(.significantDigits(2...7))))"
            } else {
                submissionMessage = engine.errorMessage ?? "Order failed."
            }

        case .limit:
            guard let size = baseSize else {
                submissionMessage = "Enter an order amount greater than 0."
                return
            }
            guard let price = parsedLimitPrice else {
                submissionMessage = "Enter a limit price."
                return
            }
            let ok = engine.placeLimitOrder(
                coin: selectedMarket.coin,
                assetID: selectedMarket.assetID,
                isBuy: side == .buy,
                limitPrice: price,
                size: size,
                leverage: leverage,
                marginMode: marginMode,
                reduceOnly: reduceOnly
            )
            if ok {
                submissionMessage = "Limit order placed at \(price.formatted(.number.precision(.significantDigits(2...7))))"
            } else {
                submissionMessage = engine.errorMessage ?? "Order failed."
            }

        case .takeProfit, .stopLoss:
            guard let triggerPrice = parsedTriggerPrice else {
                submissionMessage = "Enter a trigger price."
                return
            }
            guard engine.position(for: selectedMarket.coin) != nil else {
                submissionMessage = "先开仓，再设置止损/止盈。"
                return
            }
            let ok: Bool
            if orderKind == .stopLoss {
                ok = engine.setStopLoss(coin: selectedMarket.coin, price: triggerPrice)
            } else {
                ok = engine.setTakeProfit(coin: selectedMarket.coin, price: triggerPrice)
            }
            if ok {
                submissionMessage = "\(orderKind.title) 已设置，触发价 \(triggerPrice.formatted(.number.precision(.significantDigits(2...7))))"
            } else {
                submissionMessage = engine.errorMessage ?? "设置失败。"
            }
        }
    }

    func blockingReason() -> String? {
        return validationIssue
    }

    private func startOrderBookFeed(coin: String) {
        bookTask?.cancel()
        webSocket.disconnect()
        bookStatus = .connecting

        let stream = webSocket.connect()
        webSocket.subscribe(.l2Book(coin: coin))

        bookTask = Task { [weak self] in
            for await message in stream {
                guard !Task.isCancelled else { continue }
                if message.needsRESTSnapshotRefresh {
                    await self?.refreshOrderBook(coin: coin)
                } else if message.connectionEvent == .failed {
                    self?.bookStatus = .offline
                } else if let book = message.orderBook(), book.coin == coin {
                    self?.orderBook = book
                    self?.bookStatus = .live
                }
            }
        }
    }

    private func refreshOrderBook(coin: String) async {
        guard selectedMarket?.coin == coin else { return }
        bookStatus = .connecting
        do {
            orderBook = try await info.fetchOrderBook(coin: coin)
            bookStatus = .live
        } catch {
            bookStatus = .offline
        }
    }

    private func parseDecimal(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
        guard !normalized.isEmpty else { return nil }
        return Double(normalized)
    }

    private func formatInputPrice(_ price: Double) -> String {
        price.formatted(.number.precision(.significantDigits(2...8)).grouping(.never))
    }
}

enum OrderTicketSide: String, CaseIterable, Identifiable {
    case buy
    case sell
    var id: String { rawValue }
    var title: String { self == .buy ? "Buy" : "Sell" }
}

enum OrderTicketKind: String, CaseIterable, Identifiable {
    case limit
    case market
    case takeProfit
    case stopLoss
    var id: String { rawValue }
    var title: String {
        switch self {
        case .limit: return "Limit"
        case .market: return "Market"
        case .takeProfit: return "TP"
        case .stopLoss: return "SL"
        }
    }
    var isTrigger: Bool { self == .takeProfit || self == .stopLoss }
}
