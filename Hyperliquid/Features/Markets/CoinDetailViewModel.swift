//
//  CoinDetailViewModel.swift
//  Hyperliquid
//
//  Drives the live market detail screen: candles, order book, recent trades,
//  and top-level price context for a selected perp.
//

import Foundation
import Combine

@MainActor
final class CoinDetailViewModel: ObservableObject {
    @Published private(set) var phase: LoadPhase<CoinDetailData>
    @Published private(set) var liveStatus: LiveMarketStatus = .offline
    @Published var selectedInterval: CandleInterval = .fiveMinutes

    private let info: any HyperliquidInfoProviding
    private let webSocket: any HyperliquidWebSocketProviding
    private var liveTask: Task<Void, Never>?
    private var currentMarket: PerpMarket

    init(
        market: PerpMarket,
        info: any HyperliquidInfoProviding = InfoService(),
        webSocket: any HyperliquidWebSocketProviding = HyperliquidWebSocket()
    ) {
        self.currentMarket = market
        self.info = info
        self.webSocket = webSocket
        self.phase = .idle
    }

    deinit {
        liveTask?.cancel()
        webSocket.disconnect()
    }

    func load() async {
        phase = .loading
        do {
            let market = currentMarket
            async let orderBook = info.fetchOrderBook(coin: market.coin)
            async let candles = info.fetchCandles(coin: market.coin, interval: selectedInterval)
            phase = .loaded(
                CoinDetailData(
                    market: market,
                    orderBook: try await orderBook,
                    candles: try await candles,
                    trades: []
                )
            )
            startLiveFeeds()
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func selectMarket(_ market: PerpMarket) {
        guard market.coin != currentMarket.coin else { return }
        currentMarket = market
        liveTask?.cancel()
        webSocket.disconnect()
        liveStatus = .offline
        Task { await load() }
    }

    func setInterval(_ interval: CandleInterval) {
        guard selectedInterval != interval else { return }
        selectedInterval = interval
        Task { await reloadCandlesForSelectedInterval() }
    }

    private func reloadCandlesForSelectedInterval() async {
        guard case .loaded(var data) = phase else { return }
        do {
            data.candles = try await info.fetchCandles(coin: data.market.coin, interval: selectedInterval)
            phase = .loaded(data)
            startLiveFeeds()
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func startLiveFeeds() {
        liveTask?.cancel()
        webSocket.disconnect()
        liveStatus = .connecting

        let stream = webSocket.connect()
        let coin = currentMarket.coin
        webSocket.subscribe(.allMids)
        webSocket.subscribe(.l2Book(coin: coin))
        webSocket.subscribe(.trades(coin: coin))
        webSocket.subscribe(.candle(coin: coin, interval: selectedInterval))

        liveTask = Task { [weak self] in
            for await message in stream {
                guard !Task.isCancelled else { continue }
                if message.needsRESTSnapshotRefresh {
                    await self?.refreshSnapshotAfterReconnect(coin: coin)
                } else if message.connectionEvent == .failed {
                    self?.liveStatus = .offline
                } else {
                    self?.apply(message, coin: coin)
                }
            }
        }
    }

    private func refreshSnapshotAfterReconnect(coin: String) async {
        guard case .loaded(var data) = phase,
              data.market.coin == coin
        else { return }

        liveStatus = .connecting
        do {
            async let orderBook = info.fetchOrderBook(coin: coin)
            async let candles = info.fetchCandles(coin: coin, interval: selectedInterval)
            data.orderBook = try await orderBook
            data.candles = try await candles
            phase = .loaded(data)
            liveStatus = .live
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            liveStatus = .offline
        }
    }

    private func apply(_ message: WSMessage, coin: String) {
        guard case .loaded(var data) = phase else { return }

        if let mids = message.allMids(), let liveMid = mids[coin] {
            let previous = data.market.markPrice ?? data.market.midPrice
            data.market.markPrice = liveMid
            data.market.midPrice = liveMid
            if let previous {
                data.market.priceMove = liveMid > previous ? .up : liveMid < previous ? .down : .unchanged
            }
        } else if let book = message.orderBook(), book.coin == coin {
            data.orderBook = book
        } else if let trades = message.trades() {
            let matching = trades.filter { $0.coin == coin }
            if !matching.isEmpty {
                data.trades = Array((matching + data.trades).uniqued().prefix(80))
            }
        } else if let candle = message.candle(),
                  candle.coin == coin,
                  candle.interval == selectedInterval {
            data.candles.upsert(candle, limit: 160)
        }

        liveStatus = .live
        phase = .loaded(data)
    }
}

struct CoinDetailData: Hashable {
    var market: PerpMarket
    var orderBook: OrderBook
    var candles: [Candle]
    var trades: [RecentTrade]
}

private extension Array where Element == RecentTrade {
    func uniqued() -> [RecentTrade] {
        var seen = Set<String>()
        return filter { seen.insert($0.id).inserted }
    }
}

private extension Array where Element == Candle {
    mutating func upsert(_ candle: Candle, limit: Int) {
        if let index = firstIndex(where: { $0.startTime == candle.startTime }) {
            self[index] = candle
        } else {
            append(candle)
            sort { $0.startTime < $1.startTime }
        }

        if count > limit {
            removeFirst(count - limit)
        }
    }
}
