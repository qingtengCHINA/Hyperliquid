import XCTest
@testable import Hyperliquid

@MainActor
final class ReconnectSnapshotTests: XCTestCase {
    func testMarketsRefreshesRESTSnapshotAfterReconnectEvent() async throws {
        let initial = Self.market(markPrice: 100)
        let refreshed = Self.market(markPrice: 111)
        let info = ReconnectInfoProvider(marketsSnapshots: [[initial], [refreshed]])
        let webSocket = ReconnectWebSocket()
        let viewModel = MarketsViewModel(info: info, webSocket: webSocket)

        await viewModel.load()
        webSocket.send(.reconnected)

        try await waitUntil {
            await info.fetchMarketsCallCount >= 2
        }

        guard case .loaded(let markets) = viewModel.phase else {
            return XCTFail("Expected loaded markets after reconnect snapshot")
        }
        XCTAssertEqual(markets.first?.markPrice, 111)
        XCTAssertEqual(viewModel.liveStatus, .live)
    }

    func testCoinDetailRefreshesBookAndCandlesAfterReconnectEvent() async throws {
        let market = Self.market(markPrice: 100)
        let initialBook = Self.orderBook(bestBid: 99, bestAsk: 101)
        let refreshedBook = Self.orderBook(bestBid: 109, bestAsk: 111)
        let initialCandle = Self.candle(startTime: 1_000, close: 100)
        let refreshedCandle = Self.candle(startTime: 2_000, close: 110)
        let info = ReconnectInfoProvider(
            orderBookSnapshots: [initialBook, refreshedBook],
            candleSnapshots: [[initialCandle], [refreshedCandle]]
        )
        let webSocket = ReconnectWebSocket()
        let viewModel = CoinDetailViewModel(market: market, info: info, webSocket: webSocket)

        await viewModel.load()
        webSocket.send(.reconnected)

        try await waitUntil {
            let orderBookCount = await info.fetchOrderBookCallCount
            let candleCount = await info.fetchCandlesCallCount
            return orderBookCount >= 2 && candleCount >= 2
        }

        guard case .loaded(let data) = viewModel.phase else {
            return XCTFail("Expected loaded detail data after reconnect snapshot")
        }
        XCTAssertEqual(data.orderBook.bids.first?.price, 109)
        XCTAssertEqual(data.candles.first?.close, 110)
        XCTAssertEqual(viewModel.liveStatus, .live)
    }

    func testTradeRefreshesBookAndAccountSnapshotAfterReconnectEvent() async throws {
        let market = Self.market(markPrice: 100)
        let initialBook = Self.orderBook(bestBid: 99, bestAsk: 101)
        let refreshedBook = Self.orderBook(bestBid: 109, bestAsk: 111)
        let initialAccount = Self.accountState(withdrawable: 100)
        let refreshedAccount = Self.accountState(withdrawable: 222)
        let info = ReconnectInfoProvider(
            marketsSnapshots: [[market]],
            orderBookSnapshots: [initialBook, refreshedBook],
            accountSnapshots: [initialAccount, refreshedAccount]
        )
        let webSocket = ReconnectWebSocket()
        let viewModel = TradeViewModel(info: info, webSocket: webSocket, initialMarkets: [market])
        viewModel.selectedCoin = market.coin

        await viewModel.loadAccount(address: initialAccount.address)
        await viewModel.reloadOrderBook()
        webSocket.send(.reconnected)

        try await waitUntil {
            let orderBookCount = await info.fetchOrderBookCallCount
            let accountCount = await info.fetchAccountStateCallCount
            return orderBookCount >= 2 && accountCount >= 2
        }

        XCTAssertEqual(viewModel.orderBook?.bids.first?.price, 109)
        XCTAssertEqual(viewModel.accountState?.withdrawable, 222)
        XCTAssertEqual(viewModel.bookStatus, .live)
    }

    func testPortfolioRefreshesAccountOrdersAndFillsAfterReconnectEvent() async throws {
        let address = "0x1111111111111111111111111111111111111111"
        let initialAccount = Self.accountState(address: address, withdrawable: 100)
        let refreshedAccount = Self.accountState(address: address, withdrawable: 333)
        let initialOrder = Self.openOrder(orderID: 1, price: 100)
        let refreshedOrder = Self.openOrder(orderID: 2, price: 110)
        let initialFill = Self.fill(tradeID: 1, price: 99)
        let refreshedFill = Self.fill(tradeID: 2, price: 111)
        let info = ReconnectInfoProvider(
            accountSnapshots: [initialAccount, refreshedAccount],
            openOrderSnapshots: [[initialOrder], [refreshedOrder]],
            fillSnapshots: [[initialFill], [refreshedFill]]
        )
        let webSocket = ReconnectWebSocket()
        let viewModel = PortfolioViewModel(info: info, webSocket: webSocket)

        await viewModel.load(address: address)
        webSocket.send(.reconnected)

        try await waitUntil {
            let accountCount = await info.fetchAccountStateCallCount
            let orderCount = await info.fetchOpenOrdersCallCount
            let fillsCount = await info.fetchUserFillsCallCount
            return accountCount >= 2 && orderCount >= 2 && fillsCount >= 2
        }

        guard case .loaded(let data) = viewModel.phase else {
            return XCTFail("Expected loaded portfolio data after reconnect snapshot")
        }
        XCTAssertEqual(data.account.withdrawable, 333)
        XCTAssertEqual(data.openOrders.first?.orderID, 2)
        XCTAssertEqual(data.openOrders.first?.limitPrice, 110)
        XCTAssertEqual(data.fills.first?.tradeID, 2)
        XCTAssertEqual(data.fills.first?.price, 111)
        XCTAssertEqual(viewModel.liveStatus, .live)
    }

    private func waitUntil(
        timeoutNanoseconds: UInt64 = 1_000_000_000,
        condition: @escaping () async -> Bool
    ) async throws {
        let start = ContinuousClock.now
        while !Task.isCancelled {
            if await condition() { return }
            if start.duration(to: .now) > .nanoseconds(Int64(timeoutNanoseconds)) {
                XCTFail("Timed out waiting for async condition")
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private static func market(markPrice: Double) -> PerpMarket {
        PerpMarket(
            coin: "BTC",
            displayName: "BTC",
            baseSymbol: "BTC",
            quoteSymbol: "USDC",
            kind: .perp,
            assetID: 0,
            maxLeverage: 50,
            szDecimals: 3,
            marginTableID: 50,
            marginTiers: [MarginTier(lowerBound: 0, maxLeverage: 50)],
            isDelisted: false,
            isCanonical: nil,
            markPrice: markPrice,
            midPrice: markPrice,
            prevDayPrice: 90,
            openInterest: 1_000,
            dayVolume: 2_000,
            funding: nil
        )
    }

    private static func orderBook(bestBid: Double, bestAsk: Double) -> OrderBook {
        OrderBook(
            coin: "BTC",
            bids: [BookLevel(price: bestBid, size: 1, orderCount: 1)],
            asks: [BookLevel(price: bestAsk, size: 1, orderCount: 1)]
        )
    }

    private static func candle(startTime: Int64, close: Double) -> Candle {
        Candle(
            startTime: startTime,
            endTime: startTime + 60_000,
            coin: "BTC",
            interval: .fiveMinutes,
            open: close - 1,
            close: close,
            high: close + 1,
            low: close - 2,
            volume: 10,
            tradeCount: 2
        )
    }

    private static func accountState(
        address: String = "0x1111111111111111111111111111111111111111",
        withdrawable: Double
    ) -> AccountState {
        AccountState(
            address: address,
            marginSummary: MarginSummary(
                accountValue: withdrawable,
                totalNotionalPosition: 0,
                totalRawUsd: withdrawable,
                totalMarginUsed: 0
            ),
            crossMarginSummary: MarginSummary(
                accountValue: withdrawable,
                totalNotionalPosition: 0,
                totalRawUsd: withdrawable,
                totalMarginUsed: 0
            ),
            crossMaintenanceMarginUsed: 0,
            withdrawable: withdrawable,
            positions: [],
            time: 1_700_000_000_000
        )
    }

    private static func openOrder(orderID: Int64, price: Double) -> OpenOrder {
        OpenOrder(
            coin: "BTC",
            side: .buy,
            limitPrice: price,
            size: 1,
            originalSize: 1,
            reduceOnly: false,
            orderID: orderID,
            timestamp: 1_700_000_000_000
        )
    }

    private static func fill(tradeID: Int64, price: Double) -> UserFill {
        UserFill(
            coin: "BTC",
            price: price,
            size: 1,
            side: .buy,
            time: 1_700_000_000_000 + tradeID,
            direction: "Open Long",
            closedPnl: 0,
            orderID: tradeID,
            tradeID: tradeID,
            fee: 0.01,
            feeToken: "USDC",
            crossed: true
        )
    }
}

private actor ReconnectInfoProvider: HyperliquidInfoProviding {
    private var marketsSnapshots: [[PerpMarket]]
    private var orderBookSnapshots: [OrderBook]
    private var candleSnapshots: [[Candle]]
    private var accountSnapshots: [AccountState]
    private var openOrderSnapshots: [[OpenOrder]]
    private var fillSnapshots: [[UserFill]]

    private(set) var fetchMarketsCallCount = 0
    private(set) var fetchOrderBookCallCount = 0
    private(set) var fetchCandlesCallCount = 0
    private(set) var fetchAccountStateCallCount = 0
    private(set) var fetchOpenOrdersCallCount = 0
    private(set) var fetchUserFillsCallCount = 0

    init(
        marketsSnapshots: [[PerpMarket]] = [],
        orderBookSnapshots: [OrderBook] = [],
        candleSnapshots: [[Candle]] = [],
        accountSnapshots: [AccountState] = [],
        openOrderSnapshots: [[OpenOrder]] = [],
        fillSnapshots: [[UserFill]] = []
    ) {
        self.marketsSnapshots = marketsSnapshots
        self.orderBookSnapshots = orderBookSnapshots
        self.candleSnapshots = candleSnapshots
        self.accountSnapshots = accountSnapshots
        self.openOrderSnapshots = openOrderSnapshots
        self.fillSnapshots = fillSnapshots
    }

    func fetchMarkets() async throws -> [PerpMarket] {
        fetchMarketsCallCount += 1
        return nextMarketsSnapshot()
    }

    func fetchPerpMarkets() async throws -> [PerpMarket] {
        try await fetchMarkets()
    }

    func fetchSpotMarkets() async throws -> [PerpMarket] {
        []
    }

    func fetchAllMids() async throws -> [String: Double] {
        [:]
    }

    func fetchOrderBook(coin: String) async throws -> OrderBook {
        fetchOrderBookCallCount += 1
        return nextOrderBookSnapshot()
    }

    func fetchCandles(
        coin: String,
        interval: CandleInterval,
        endTime: Date
    ) async throws -> [Candle] {
        fetchCandlesCallCount += 1
        return nextCandleSnapshot()
    }

    func fetchAccountState(address: String) async throws -> AccountState {
        fetchAccountStateCallCount += 1
        return nextAccountSnapshot()
    }

    func fetchClearinghouseState(address: String) async throws -> [String: Any] {
        throw HyperliquidError.decoding("Not implemented in reconnect test fake")
    }

    func fetchOpenOrders(address: String) async throws -> [OpenOrder] {
        fetchOpenOrdersCallCount += 1
        return nextOpenOrderSnapshot()
    }

    func fetchUserFills(address: String) async throws -> [UserFill] {
        fetchUserFillsCallCount += 1
        return nextFillSnapshot()
    }

    private func nextMarketsSnapshot() -> [PerpMarket] {
        if marketsSnapshots.count > 1 {
            return marketsSnapshots.removeFirst()
        }
        guard let last = marketsSnapshots.last else {
            preconditionFailure("Reconnect test fake was not configured with market snapshots")
        }
        return last
    }

    private func nextOrderBookSnapshot() -> OrderBook {
        if orderBookSnapshots.count > 1 {
            return orderBookSnapshots.removeFirst()
        }
        guard let last = orderBookSnapshots.last else {
            preconditionFailure("Reconnect test fake was not configured with order book snapshots")
        }
        return last
    }

    private func nextCandleSnapshot() -> [Candle] {
        if candleSnapshots.count > 1 {
            return candleSnapshots.removeFirst()
        }
        guard let last = candleSnapshots.last else {
            preconditionFailure("Reconnect test fake was not configured with candle snapshots")
        }
        return last
    }

    private func nextAccountSnapshot() -> AccountState {
        if accountSnapshots.count > 1 {
            return accountSnapshots.removeFirst()
        }
        guard let last = accountSnapshots.last else {
            preconditionFailure("Reconnect test fake was not configured with account snapshots")
        }
        return last
    }

    private func nextOpenOrderSnapshot() -> [OpenOrder] {
        if openOrderSnapshots.count > 1 {
            return openOrderSnapshots.removeFirst()
        }
        guard let last = openOrderSnapshots.last else {
            preconditionFailure("Reconnect test fake was not configured with open order snapshots")
        }
        return last
    }

    private func nextFillSnapshot() -> [UserFill] {
        if fillSnapshots.count > 1 {
            return fillSnapshots.removeFirst()
        }
        guard let last = fillSnapshots.last else {
            preconditionFailure("Reconnect test fake was not configured with fill snapshots")
        }
        return last
    }
}

private final class ReconnectWebSocket: HyperliquidWebSocketProviding {
    private var continuation: AsyncStream<WSMessage>.Continuation?
    private(set) var subscriptions: [WSSubscription] = []
    private(set) var didDisconnect = false

    func connect() -> AsyncStream<WSMessage> {
        AsyncStream { continuation in
            self.continuation = continuation
            continuation.yield(WSMessage(
                channel: "connection",
                data: ["event": WSConnectionEvent.connected.rawValue]
            ))
        }
    }

    func subscribe(_ subscription: WSSubscription) {
        subscriptions.append(subscription)
    }

    func unsubscribe(_ subscription: WSSubscription) {}

    func disconnect() {
        didDisconnect = true
        continuation?.finish()
        continuation = nil
    }

    func send(_ event: WSConnectionEvent) {
        continuation?.yield(WSMessage(
            channel: "connection",
            data: ["event": event.rawValue]
        ))
    }
}
