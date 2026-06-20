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
    @Published var tif: TimeInForce = .gtc
    @Published private(set) var orderBook: OrderBook?
    @Published private(set) var bookStatus: LiveMarketStatus = .offline
    @Published private(set) var isSubmitting = false
    @Published private(set) var submissionMessage: String?

    private let info: any HyperliquidInfoProviding
    private let webSocket: any HyperliquidWebSocketProviding
    private var bookTask: Task<Void, Never>?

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
        webSocket.disconnect()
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
            return parsedLimitPrice
        }
    }

    var notional: Double? {
        guard let effectivePrice, let parsedSize else { return nil }
        return effectivePrice * parsedSize
    }

    var validationIssue: String? {
        guard let selectedMarket else { return "Choose a market." }
        guard let size = parsedSize, size > 0 else { return "Enter an order size greater than 0." }

        switch orderKind {
        case .limit:
            guard let price = parsedLimitPrice, price > 0 else {
                return "Enter a limit price greater than 0."
            }
        case .market:
            guard selectedMarket.markPrice != nil else {
                return "Market orders need a live mark price."
            }
        case .takeProfit, .stopLoss:
            guard let triggerPrice = parsedLimitPrice, triggerPrice > 0 else {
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
            await reloadOrderBook()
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
        Task { await reloadOrderBook() }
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

    func prefillLimitPrice(force: Bool = false) {
        guard force || priceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let price = selectedMarket?.markPrice else { return }
        priceText = formatInputPrice(price)
    }

    func submitVirtual(engine: VirtualTradingEngine) {
        submissionMessage = nil
        guard validationIssue == nil,
              let selectedMarket,
              let size = parsedSize
        else {
            submissionMessage = validationIssue ?? "Complete the order ticket first."
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        switch orderKind {
        case .market:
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
                reduceOnly: reduceOnly
            )
            if ok {
                submissionMessage = "Virtual \(side.title) order filled at \(price.formatted(.number.precision(.significantDigits(2...7))))"
            } else {
                submissionMessage = engine.errorMessage ?? "Order failed."
            }

        case .limit:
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
                reduceOnly: reduceOnly
            )
            if ok {
                submissionMessage = "Limit order placed at \(price.formatted(.number.precision(.significantDigits(2...7))))"
            } else {
                submissionMessage = engine.errorMessage ?? "Order failed."
            }

        case .takeProfit, .stopLoss:
            guard let triggerPrice = parsedLimitPrice else {
                submissionMessage = "Enter a trigger price."
                return
            }
            let ok = engine.placeLimitOrder(
                coin: selectedMarket.coin,
                assetID: selectedMarket.assetID,
                isBuy: side == .buy,
                limitPrice: triggerPrice,
                size: size,
                reduceOnly: true
            )
            if ok {
                submissionMessage = "\(orderKind.title) order placed at trigger \(triggerPrice.formatted(.number.precision(.significantDigits(2...7))))"
            } else {
                submissionMessage = engine.errorMessage ?? "Order failed."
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
