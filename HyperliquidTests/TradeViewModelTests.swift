import XCTest
@testable import HyperExchange

@MainActor
final class TradeViewModelTests: XCTestCase {
    func testValidationRejectsMissingSize() {
        let viewModel = Self.makeViewModel()
        viewModel.priceText = "100"
        viewModel.sizeText = "0"

        XCTAssertEqual(viewModel.validationIssue, "Enter an order amount greater than 0.")
    }

    func testValidationRejectsMissingLimitPrice() {
        let viewModel = Self.makeViewModel()
        viewModel.orderKind = .limit
        viewModel.sizeText = "0.1"
        viewModel.priceText = ""

        XCTAssertEqual(viewModel.validationIssue, "Enter a limit price greater than 0.")
    }

    func testMarketOrderUsesMarkPriceWithSlippage() {
        let viewModel = Self.makeViewModel(markPrice: 100)
        viewModel.orderKind = .market
        viewModel.side = .buy
        viewModel.sizeText = "0.1"
        viewModel.slippageText = "1"

        XCTAssertEqual(viewModel.effectivePrice, 101)
        XCTAssertNil(viewModel.validationIssue)
    }

    /// Size input is a USDC order amount. `notional` is that USDC value directly,
    /// and `baseSize` is the converted base-asset size (USDC / effective price).
    func testNotionalIsEnteredUSDCAndBaseSizeConverts() {
        let viewModel = Self.makeViewModel(markPrice: 100)
        viewModel.orderKind = .market
        viewModel.side = .sell
        viewModel.sizeText = "0.2"
        viewModel.slippageText = "0"

        XCTAssertEqual(viewModel.effectivePrice, 100)
        XCTAssertEqual(viewModel.notional, 0.2)
        let baseSize = try! XCTUnwrap(viewModel.baseSize)
        XCTAssertEqual(baseSize, 0.002, accuracy: 1e-9)
    }

    func testEstimatedMarginUsesLeverage() {
        let viewModel = Self.makeViewModel(markPrice: 100)
        viewModel.orderKind = .market
        viewModel.sizeText = "100" // USDC notional
        viewModel.slippageText = "0"
        viewModel.leverage = 10

        XCTAssertEqual(viewModel.notional, 100)
        let margin = try! XCTUnwrap(viewModel.estimatedMargin)
        XCTAssertEqual(margin, 10, accuracy: 1e-9)
    }

    func testClampLeverageRespectsMarketMax() {
        let viewModel = Self.makeViewModel(markPrice: 100)
        viewModel.leverage = 999
        viewModel.clampLeverageToMarket()
        XCTAssertEqual(viewModel.leverage, 50) // market maxLeverage in fixture
    }

    /// Builds a view model with no-op network fakes so the pure-logic paths
    /// (effective price, notional, validation) are exercised without spinning
    /// up a real `URLSession`-backed `HyperliquidWebSocket`, whose delegate
    /// teardown crashes the test host when deallocated mid-suite.
    private static func makeViewModel(markPrice: Double = 1234.5) -> TradeViewModel {
        TradeViewModel(info: NoOpInfoProvider(), webSocket: NoOpWebSocket(), initialMarkets: [market(markPrice: markPrice)])
    }

    private static func market(markPrice: Double = 1234.5) -> PerpMarket {
        PerpMarket(
            coin: "BTC",
            displayName: "BTC",
            baseSymbol: "BTC",
            quoteSymbol: "USDC",
            kind: .perp,
            assetID: 0,
            maxLeverage: 50,
            szDecimals: 3,
            marginTableID: 0,
            marginTiers: [],
            isDelisted: false,
            isCanonical: nil,
            category: .crypto,
            markPrice: markPrice,
            midPrice: markPrice,
            prevDayPrice: markPrice * 0.98,
            dayVolume: 1_000_000
        )
    }
}

// MARK: - No-op network fakes

/// No-op `HyperliquidInfoProviding` for unit tests that never touch the network.
/// Throwing on every call makes accidental fetches surface loudly instead of
/// hanging or hitting the real API.
private final class NoOpInfoProvider: HyperliquidInfoProviding {
    func fetchMarkets() async throws -> [PerpMarket] { throw HyperliquidError.decoding("NoOp") }
    func fetchPerpMarkets() async throws -> [PerpMarket] { throw HyperliquidError.decoding("NoOp") }
    func fetchSpotMarkets() async throws -> [PerpMarket] { throw HyperliquidError.decoding("NoOp") }
    func fetchPerpCategories() async throws -> [String: String] { throw HyperliquidError.decoding("NoOp") }
    func fetchAllMids() async throws -> [String: Double] { throw HyperliquidError.decoding("NoOp") }
    func fetchOrderBook(coin: String) async throws -> OrderBook { throw HyperliquidError.decoding("NoOp") }
    func fetchCandles(coin: String, interval: CandleInterval, endTime: Date) async throws -> [Candle] { throw HyperliquidError.decoding("NoOp") }
    func fetchAccountState(address: String) async throws -> AccountState { throw HyperliquidError.decoding("NoOp") }
    func fetchClearinghouseState(address: String) async throws -> [String: Any] { throw HyperliquidError.decoding("NoOp") }
    func fetchOpenOrders(address: String) async throws -> [OpenOrder] { throw HyperliquidError.decoding("NoOp") }
    func fetchUserFills(address: String) async throws -> [UserFill] { throw HyperliquidError.decoding("NoOp") }
}

/// No-op `HyperliquidWebSocketProviding`. Emits nothing, never connects, owns no
/// `URLSession` delegate — so it cannot crash the host during teardown.
private final class NoOpWebSocket: HyperliquidWebSocketProviding {
    func connect() -> AsyncStream<WSMessage> { AsyncStream { _ in } }
    func subscribe(_ subscription: WSSubscription) {}
    func unsubscribe(_ subscription: WSSubscription) {}
    func disconnect() {}
}
