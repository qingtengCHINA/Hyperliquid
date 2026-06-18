import XCTest
@testable import Hyperliquid

@MainActor
final class TradeViewModelTests: XCTestCase {
    func testOrderValidationRejectsSizeBeyondMarketSzDecimals() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.priceText = "1234.5"
        viewModel.sizeText = "0.1234"

        XCTAssertEqual(
            viewModel.validationIssue,
            "Size supports up to 3 decimals for BTC-USDC."
        )
    }

    func testOrderValidationRejectsPriceBeyondPerpDecimalLimit() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.priceText = "123.4567"
        viewModel.sizeText = "0.123"

        XCTAssertEqual(
            viewModel.validationIssue,
            "Price supports up to 3 decimals for BTC-USDC."
        )
    }

    func testOrderValidationRejectsNonIntegerPriceBeyondFiveSignificantFigures() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 1)])
        viewModel.priceText = "12345.6"
        viewModel.sizeText = "0.1"

        XCTAssertEqual(
            viewModel.validationIssue,
            "Price supports up to 5 significant figures unless it is an integer."
        )
    }

    func testOrderValidationAllowsIntegerPriceBeyondFiveSignificantFigures() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 1)])
        viewModel.priceText = "123456"
        viewModel.sizeText = "0.1"

        XCTAssertNil(viewModel.validationIssue)
    }

    func testTriggerValidationUsesPricePrecisionRules() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 4)])
        viewModel.orderKind = .takeProfit
        viewModel.triggerPriceText = "12.345"
        viewModel.sizeText = "0.1234"
        viewModel.slippageText = "1"

        XCTAssertEqual(
            viewModel.validationIssue,
            "Price supports up to 2 decimals for BTC-USDC."
        )
    }

    func testMarketBuyGeneratedPriceRoundsUpToValidPerpTick() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 1234.567)])
        viewModel.orderKind = .market
        viewModel.side = .buy
        viewModel.sizeText = "0.123"
        viewModel.slippageText = "1"

        XCTAssertEqual(viewModel.effectivePrice, 1247.0)
        XCTAssertNil(viewModel.validationIssue)
    }

    func testMarketSellGeneratedPriceRoundsDownToValidPerpTick() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 1234.567)])
        viewModel.orderKind = .market
        viewModel.side = .sell
        viewModel.sizeText = "0.123"
        viewModel.slippageText = "1"

        XCTAssertEqual(viewModel.effectivePrice, 1222.2)
        XCTAssertNil(viewModel.validationIssue)
    }

    func testTriggerGeneratedPriceRoundsBySideAfterTriggerValidation() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.orderKind = .stopLoss
        viewModel.side = .sell
        viewModel.triggerPriceText = "1000"
        viewModel.sizeText = "0.123"
        viewModel.slippageText = "0.25"

        XCTAssertEqual(viewModel.effectivePrice, 997.5)
        XCTAssertNil(viewModel.validationIssue)
    }

    func testOpeningOrderValidationRejectsNotionalBelowMinimum() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.priceText = "100"
        viewModel.sizeText = "0.099"

        XCTAssertEqual(
            viewModel.validationIssue,
            "Opening orders must be at least US$10 notional."
        )
    }

    func testReduceOnlyOrderValidationDoesNotBlockSmallNotionalClose() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.priceText = "100"
        viewModel.sizeText = "0.099"
        viewModel.reduceOnly = true

        XCTAssertNil(viewModel.validationIssue)
    }

    func testAccountContextExposesWithdrawableBalanceAndSelectedPosition() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.setAccountStateForTesting(Self.accountState(
            withdrawable: 42.5,
            positions: [Self.position(coin: "BTC", size: 0.25)]
        ))

        XCTAssertEqual(viewModel.availableBalance, 42.5)
        XCTAssertEqual(viewModel.selectedPosition?.coin, "BTC")
        XCTAssertEqual(viewModel.selectedPosition?.size, 0.25)
    }

    func testReduceOnlySellRejectsSizeAboveCurrentLongPosition() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.priceText = "100"
        viewModel.sizeText = "0.251"
        viewModel.reduceOnly = true
        viewModel.side = .sell
        viewModel.setAccountStateForTesting(Self.accountState(
            positions: [Self.position(coin: "BTC", size: 0.25)]
        ))

        XCTAssertEqual(
            viewModel.validationIssue,
            "Reduce-only size exceeds current BTC-USDC position (0.25)."
        )
    }

    func testReduceOnlyBuyRejectsWhenOnlyLongPositionExists() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.priceText = "100"
        viewModel.sizeText = "0.1"
        viewModel.reduceOnly = true
        viewModel.side = .buy
        viewModel.setAccountStateForTesting(Self.accountState(
            positions: [Self.position(coin: "BTC", size: 0.25)]
        ))

        XCTAssertEqual(
            viewModel.validationIssue,
            "Buy reduce-only can only reduce a short BTC-USDC position."
        )
    }

    func testTriggerOrderUsesPositionReduceOnlyValidation() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3)])
        viewModel.orderKind = .stopLoss
        viewModel.side = .sell
        viewModel.triggerPriceText = "100"
        viewModel.sizeText = "0.1"
        viewModel.slippageText = "1"
        viewModel.setAccountStateForTesting(Self.accountState(
            positions: [Self.position(coin: "ETH", size: 1)]
        ))

        XCTAssertEqual(
            viewModel.validationIssue,
            "No long BTC-USDC position to reduce."
        )
    }

    func testMarketBuyOrderBookFillEstimateUsesAskDepth() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 100)])
        viewModel.orderKind = .market
        viewModel.side = .buy
        viewModel.sizeText = "1.5"
        viewModel.slippageText = "5"
        viewModel.setOrderBookForTesting(Self.orderBook(
            bids: [BookLevel(price: 99, size: 10, orderCount: 1)],
            asks: [
                BookLevel(price: 101, size: 1, orderCount: 1),
                BookLevel(price: 102, size: 1, orderCount: 1)
            ]
        ))

        let estimate = try! XCTUnwrap(viewModel.orderBookFillEstimate)
        XCTAssertEqual(estimate.filledSize, 1.5, accuracy: 1e-12)
        XCTAssertEqual(estimate.averagePrice ?? 0, 101.33333333333333, accuracy: 1e-12)
        XCTAssertEqual(estimate.slippageFraction ?? 0, 0.01333333333333328, accuracy: 1e-12)
        XCTAssertEqual(estimate.fillFraction, 1, accuracy: 1e-12)
        XCTAssertTrue(estimate.isFullyCovered)
    }

    func testMarketSellOrderBookFillEstimateUsesBidDepth() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 100)])
        viewModel.orderKind = .market
        viewModel.side = .sell
        viewModel.sizeText = "1.5"
        viewModel.slippageText = "5"
        viewModel.setOrderBookForTesting(Self.orderBook(
            bids: [
                BookLevel(price: 99, size: 1, orderCount: 1),
                BookLevel(price: 98, size: 1, orderCount: 1)
            ],
            asks: [BookLevel(price: 101, size: 10, orderCount: 1)]
        ))

        let estimate = try! XCTUnwrap(viewModel.orderBookFillEstimate)
        XCTAssertEqual(estimate.filledSize, 1.5, accuracy: 1e-12)
        XCTAssertEqual(estimate.averagePrice ?? 0, 98.66666666666667, accuracy: 1e-12)
        XCTAssertEqual(estimate.slippageFraction ?? 0, 0.01333333333333328, accuracy: 1e-12)
        XCTAssertTrue(estimate.isFullyCovered)
    }

    func testOrderBookFillEstimateRespectsGeneratedLimitPriceAndPartialCoverage() {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 100)])
        viewModel.orderKind = .market
        viewModel.side = .buy
        viewModel.sizeText = "2"
        viewModel.slippageText = "1"
        viewModel.setOrderBookForTesting(Self.orderBook(
            bids: [BookLevel(price: 99, size: 10, orderCount: 1)],
            asks: [
                BookLevel(price: 100.5, size: 1, orderCount: 1),
                BookLevel(price: 102, size: 1, orderCount: 1)
            ]
        ))

        XCTAssertEqual(viewModel.effectivePrice, 101)
        let estimate = try! XCTUnwrap(viewModel.orderBookFillEstimate)
        XCTAssertEqual(estimate.filledSize, 1, accuracy: 1e-12)
        XCTAssertEqual(estimate.averagePrice ?? 0, 100.5, accuracy: 1e-12)
        XCTAssertEqual(estimate.fillFraction, 0.5, accuracy: 1e-12)
        XCTAssertFalse(estimate.isFullyCovered)
    }

    func testRiskEstimateUsesInitialAndMaintenanceMarginRates() throws {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 100)])
        viewModel.priceText = "100"
        viewModel.sizeText = "1"
        viewModel.leverageText = "10"

        let risk = try XCTUnwrap(viewModel.orderRiskEstimate)
        XCTAssertEqual(risk.openingNotional, 100, accuracy: 1e-12)
        XCTAssertEqual(risk.initialMarginRequired ?? 0, 10, accuracy: 1e-12)
        XCTAssertEqual(risk.maintenanceMarginRequired ?? 0, 1, accuracy: 1e-12)
        XCTAssertEqual(risk.maintenanceMarginRate ?? 0, 0.01, accuracy: 1e-12)
        XCTAssertEqual(risk.maxLeverageAtTier, 50)
    }

    func testRiskEstimateUsesHigherMaintenanceRateForUpperTier() throws {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(
            szDecimals: 3,
            markPrice: 100,
            marginTiers: [
                MarginTier(lowerBound: 0, maxLeverage: 50),
                MarginTier(lowerBound: 1_000, maxLeverage: 25)
            ]
        )])
        viewModel.priceText = "100"
        viewModel.sizeText = "20"
        viewModel.leverageText = "10"

        let risk = try XCTUnwrap(viewModel.orderRiskEstimate)
        XCTAssertEqual(risk.postPositionNotional, 2_000, accuracy: 1e-12)
        XCTAssertEqual(risk.maintenanceMarginRequired ?? 0, 30, accuracy: 1e-12)
        XCTAssertEqual(risk.maintenanceMarginRate ?? 0, 0.02, accuracy: 1e-12)
        XCTAssertEqual(risk.maxLeverageAtTier, 25)
    }

    func testIsolatedRiskEstimateComputesLiquidationPrice() throws {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 100)])
        viewModel.leverageMode = .isolated
        viewModel.priceText = "100"
        viewModel.sizeText = "1"
        viewModel.leverageText = "10"

        let risk = try XCTUnwrap(viewModel.orderRiskEstimate)
        XCTAssertEqual(risk.liquidationPrice ?? 0, 90.9090909090909, accuracy: 1e-9)
        XCTAssertEqual(risk.liquidationNote, "逐仓估算")
    }

    func testCrossRiskEstimateUsesAccountEquityForLiquidationEstimate() throws {
        let viewModel = TradeViewModel(initialMarkets: [Self.market(szDecimals: 3, markPrice: 100)])
        viewModel.priceText = "100"
        viewModel.sizeText = "1"
        viewModel.leverageText = "10"
        viewModel.setAccountStateForTesting(Self.accountState(
            accountValue: 20,
            crossMaintenanceMarginUsed: 0
        ))

        let risk = try XCTUnwrap(viewModel.orderRiskEstimate)
        XCTAssertEqual(risk.liquidationPrice ?? 0, 80.8080808080808, accuracy: 1e-9)
        XCTAssertEqual(risk.liquidationNote, "全仓估算")
    }

    func testSubmitRejectsMainnetBeforeTicketValidation() async {
        let viewModel = TradeViewModel()
        let exchange = ExchangeService(environment: .mainnet, signer: TradeViewModelTestSigner())

        await viewModel.submit(
            environment: .mainnet,
            walletState: .agentReady(address: "0x1111111111111111111111111111111111111111"),
            exchange: exchange
        )

        XCTAssertEqual(viewModel.submissionMessage, "Switch to Testnet before trying order placement.")
        XCTAssertFalse(viewModel.isSubmitting)
    }

    func testUpdateLeverageRejectsMainnetBeforeLeverageValidation() async {
        let viewModel = TradeViewModel()
        let exchange = ExchangeService(environment: .mainnet, signer: TradeViewModelTestSigner())

        await viewModel.updateLeverage(
            environment: .mainnet,
            walletState: .agentReady(address: "0x1111111111111111111111111111111111111111"),
            exchange: exchange
        )

        XCTAssertEqual(viewModel.submissionMessage, "Switch to Testnet before updating leverage.")
        XCTAssertFalse(viewModel.isUpdatingLeverage)
    }

    func testUpdateIsolatedMarginRejectsMainnetBeforeValidation() async {
        let viewModel = TradeViewModel()
        let exchange = ExchangeService(environment: .mainnet, signer: TradeViewModelTestSigner())

        await viewModel.updateIsolatedMargin(
            environment: .mainnet,
            walletState: .agentReady(address: "0x1111111111111111111111111111111111111111"),
            exchange: exchange
        )

        XCTAssertEqual(viewModel.submissionMessage, "Switch to Testnet before updating isolated margin.")
        XCTAssertFalse(viewModel.isUpdatingIsolatedMargin)
    }

    func testUpdateIsolatedMarginRejectsReadOnlyBeforeValidation() async {
        let viewModel = TradeViewModel()
        let exchange = ExchangeService(environment: .testnet, signer: TradeViewModelTestSigner())

        await viewModel.updateIsolatedMargin(
            environment: .testnet,
            walletState: .readOnly(address: "0x1111111111111111111111111111111111111111"),
            exchange: exchange
        )

        XCTAssertEqual(
            viewModel.submissionMessage,
            "Agent signing is not configured yet. Read-only addresses cannot update isolated margin."
        )
        XCTAssertFalse(viewModel.isUpdatingIsolatedMargin)
    }

    func testBlockingReasonsKeepMainnetWritesClosed() {
        let viewModel = TradeViewModel()
        let state = WalletManager.State.agentReady(address: "0x1111111111111111111111111111111111111111")

        XCTAssertEqual(
            viewModel.blockingReason(environment: .mainnet, walletState: state),
            "Trading is gated to Testnet until signing and QA are complete."
        )
        XCTAssertEqual(
            viewModel.leverageBlockingReason(environment: .mainnet, walletState: state),
            "Leverage updates are gated to Testnet until live QA is complete."
        )
        XCTAssertEqual(
            viewModel.isolatedMarginBlockingReason(environment: .mainnet, walletState: state),
            "Isolated margin updates are gated to Testnet until live QA is complete."
        )
    }

    private static func market(szDecimals: Int, markPrice: Double = 1234.5) -> PerpMarket {
        market(
            szDecimals: szDecimals,
            markPrice: markPrice,
            marginTiers: [MarginTier(lowerBound: 0, maxLeverage: 50)]
        )
    }

    private static func market(
        szDecimals: Int,
        markPrice: Double = 1234.5,
        marginTiers: [MarginTier]
    ) -> PerpMarket {
        PerpMarket(
            coin: "BTC",
            displayName: "BTC",
            baseSymbol: "BTC",
            quoteSymbol: "USDC",
            kind: .perp,
            assetID: 0,
            maxLeverage: 50,
            szDecimals: szDecimals,
            marginTableID: 50,
            marginTiers: marginTiers,
            isDelisted: false,
            isCanonical: nil,
            markPrice: markPrice,
            midPrice: markPrice,
            prevDayPrice: 1200,
            openInterest: nil,
            dayVolume: nil,
            funding: nil
        )
    }

    private static func accountState(
        accountValue: Double? = nil,
        crossMaintenanceMarginUsed: Double? = nil,
        withdrawable: Double? = nil,
        positions: [PerpPosition] = []
    ) -> AccountState {
        AccountState(
            address: "0x1111111111111111111111111111111111111111",
            marginSummary: MarginSummary(
                accountValue: accountValue,
                totalNotionalPosition: nil,
                totalRawUsd: nil,
                totalMarginUsed: nil
            ),
            crossMarginSummary: MarginSummary(
                accountValue: accountValue,
                totalNotionalPosition: nil,
                totalRawUsd: nil,
                totalMarginUsed: nil
            ),
            crossMaintenanceMarginUsed: crossMaintenanceMarginUsed,
            withdrawable: withdrawable,
            positions: positions,
            time: nil
        )
    }

    private static func position(coin: String, size: Double) -> PerpPosition {
        PerpPosition(
            coin: coin,
            size: size,
            entryPrice: nil,
            positionValue: nil,
            unrealizedPnl: nil,
            returnOnEquity: nil,
            liquidationPrice: nil,
            marginUsed: nil,
            leverage: nil,
            maxLeverage: nil
        )
    }

    private static func orderBook(bids: [BookLevel], asks: [BookLevel]) -> OrderBook {
        OrderBook(coin: "BTC", bids: bids, asks: asks)
    }
}

private struct TradeViewModelTestSigner: ActionSigning {
    nonisolated let vaultAddress: String? = nil

    func sign(
        action: HyperliquidWireValue,
        nonce: Int,
        isMainnet: Bool,
        expiresAfter: Int?
    ) async throws -> EIP712Signature {
        XCTFail("TradeViewModel should reject mainnet writes before signing.")
        throw HyperliquidError.signing("Unexpected signing attempt")
    }
}
