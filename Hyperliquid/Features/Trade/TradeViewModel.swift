//
//  TradeViewModel.swift
//  Hyperliquid
//
//  Safe order-ticket state for Phase 3. It builds fully typed order drafts but
//  keeps actual submission gated behind testnet + agent signing.
//

import Foundation
import Combine

@MainActor
final class TradeViewModel: ObservableObject {
    private static let minimumOpeningOrderNotional = 10.0

    @Published private(set) var phase: LoadPhase<[PerpMarket]> = .idle
    @Published var selectedCoin: String = ""
    @Published var side: OrderTicketSide = .buy
    @Published var orderKind: OrderTicketKind = .limit
    @Published var priceText: String = ""
    @Published var triggerPriceText: String = ""
    @Published var sizeText: String = ""
    @Published var slippageText: String = "1.0"
    @Published var leverageText: String = ""
    @Published var leverageMode: LeverageMode = .cross
    @Published var isolatedMarginText: String = ""
    @Published var isolatedMarginAdjustment: IsolatedMarginAdjustment = .add
    @Published var reduceOnly = false
    @Published var tif: TimeInForce = .gtc
    @Published private(set) var orderBook: OrderBook?
    @Published private(set) var bookStatus: LiveMarketStatus = .offline
    @Published private(set) var accountState: AccountState?
    @Published private(set) var isLoadingAccountState = false
    @Published private(set) var accountStateMessage: String?
    @Published private(set) var isSubmitting = false
    @Published private(set) var isUpdatingLeverage = false
    @Published private(set) var isUpdatingIsolatedMargin = false
    @Published private(set) var submissionMessage: String?

    private let info: any HyperliquidInfoProviding
    private let webSocket: any HyperliquidWebSocketProviding
    private var bookTask: Task<Void, Never>?
    private var accountAddress: String?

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

    var parsedTriggerPrice: Double? {
        parseDecimal(triggerPriceText)
    }

    var parsedSize: Double? {
        parseDecimal(sizeText)
    }

    var parsedSlippagePercent: Double? {
        parseDecimal(slippageText)
    }

    var parsedLeverage: Int? {
        let normalized = leverageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        return Int(normalized)
    }

    var parsedIsolatedMarginAmount: Double? {
        parseDecimal(isolatedMarginText)
    }

    var effectivePrice: Double? {
        switch orderKind {
        case .limit:
            return parsedLimitPrice
        case .market, .takeProfit, .stopLoss:
            guard let selectedMarket else { return nil }
            let referencePrice: Double?
            if orderKind.isTrigger {
                referencePrice = parsedTriggerPrice
            } else {
                referencePrice = selectedMarket.markPrice
            }

            guard let referencePrice,
                  let slippage = parsedSlippagePercent,
                  slippage >= 0
            else { return nil }

            let multiplier = side == .buy ? 1 + slippage / 100 : 1 - slippage / 100
            return roundedGeneratedPrice(
                max(referencePrice * multiplier, 0),
                market: selectedMarket,
                side: side
            )
        }
    }

    var notional: Double? {
        guard let effectivePrice, let parsedSize else { return nil }
        return effectivePrice * parsedSize
    }

    var availableBalance: Double? {
        accountState?.withdrawable
    }

    var selectedPosition: PerpPosition? {
        guard let selectedMarket else { return nil }
        return accountState?.activePositions.first { $0.coin == selectedMarket.coin }
    }

    var orderBookFillEstimate: OrderBookFillEstimate? {
        guard orderKind == .market,
              let orderBook,
              let size = parsedSize,
              size > 0
        else { return nil }

        let referencePrice = selectedMarket?.markPrice ?? selectedMarket?.midPrice
        return OrderBookFillEstimate(
            side: side,
            requestedSize: size,
            levels: side == .buy ? orderBook.asks : orderBook.bids,
            referencePrice: referencePrice,
            limitPrice: effectivePrice
        )
    }

    var orderRiskEstimate: OrderRiskEstimate? {
        guard let selectedMarket,
              selectedMarket.isPerp,
              let executionPrice = effectivePrice,
              executionPrice > 0,
              let orderSize = parsedSize,
              orderSize > 0
        else { return nil }

        let signedOrderSize = side == .buy ? orderSize : -orderSize
        let currentPosition = selectedPosition
        let currentSize = currentPosition?.size ?? 0
        let currentEntryPrice = currentPosition?.entryPrice
        let postSize = currentSize + signedOrderSize
        let postEntryPrice = averageEntryPrice(
            currentSize: currentSize,
            currentEntryPrice: currentEntryPrice,
            orderSize: signedOrderSize,
            executionPrice: executionPrice
        )

        let leverage = Double(
            parsedLeverage
                ?? currentPosition?.leverage?.value
                ?? max(selectedMarket.maxLeverage, 1)
        )
        let openingSize = reduceOnly || orderKind.isTrigger
            ? 0
            : openingSizeDelta(currentSize: currentSize, orderSize: signedOrderSize)
        let openingNotional = openingSize * executionPrice
        let initialMarginRequired = leverage > 0 ? openingNotional / leverage : nil
        let postPositionNotional = abs(postSize) * executionPrice
        let maintenanceMarginRequired = selectedMarket.maintenanceMargin(forNotional: postPositionNotional)
        let maintenanceMarginRate = selectedMarket.maintenanceMarginRate(forNotional: postPositionNotional)
        let liquidation = liquidationEstimate(
            market: selectedMarket,
            currentPosition: currentPosition,
            currentSize: currentSize,
            postSize: postSize,
            postEntryPrice: postEntryPrice,
            postPositionNotional: postPositionNotional,
            initialMarginRequired: initialMarginRequired ?? 0,
            maintenanceMarginRequired: maintenanceMarginRequired ?? 0,
            maintenanceMarginRate: maintenanceMarginRate ?? 0
        )

        return OrderRiskEstimate(
            openingNotional: openingNotional,
            initialMarginRequired: initialMarginRequired,
            postPositionNotional: postPositionNotional,
            maintenanceMarginRequired: maintenanceMarginRequired,
            maintenanceMarginRate: maintenanceMarginRate,
            maxLeverageAtTier: selectedMarket.marginTier(forNotional: postPositionNotional)?.maxLeverage,
            liquidationPrice: liquidation.price,
            liquidationNote: liquidation.note
        )
    }

    var validationIssue: String? {
        guard let selectedMarket else { return "Choose a market." }
        guard let size = parsedSize, size > 0 else { return "Enter an order size greater than 0." }
        guard hasAtMostDecimalPlaces(sizeText, maxDecimals: selectedMarket.szDecimals) else {
            return "Size supports up to \(selectedMarket.szDecimals) decimals for \(selectedMarket.pairName)."
        }

        switch orderKind {
        case .limit:
            guard let price = parsedLimitPrice, price > 0 else {
                return "Enter a limit price greater than 0."
            }
            if let issue = pricePrecisionIssue(priceText, market: selectedMarket) {
                return issue
            }
        case .market:
            guard selectedMarket.markPrice != nil else {
                return "Market orders need a live mark price."
            }
            guard let slippage = parsedSlippagePercent, slippage >= 0, slippage <= 20 else {
                return "Set slippage between 0% and 20%."
            }
        case .takeProfit, .stopLoss:
            guard let triggerPrice = parsedTriggerPrice, triggerPrice > 0 else {
                return "Enter a trigger price greater than 0."
            }
            if let issue = pricePrecisionIssue(triggerPriceText, market: selectedMarket) {
                return issue
            }
            guard let slippage = parsedSlippagePercent, slippage >= 0, slippage <= 20 else {
                return "Set slippage between 0% and 20%."
            }
        }

        if let issue = reduceOnlyPositionValidationIssue(
            market: selectedMarket,
            size: size
        ) {
            return issue
        }

        if shouldEnforceMinimumOpeningNotional,
           let notional,
           notional < Self.minimumOpeningOrderNotional {
            let minimum = Self.minimumOpeningOrderNotional.formatted(.currency(code: "USD").precision(.fractionLength(0)))
            return "Opening orders must be at least \(minimum) notional."
        }

        return nil
    }

    var leverageValidationIssue: String? {
        guard let market = selectedMarket else { return "Choose a market before updating leverage." }
        guard let leverage = parsedLeverage, leverage > 0 else {
            return "Enter leverage greater than 0."
        }
        guard market.maxLeverage <= 0 || leverage <= market.maxLeverage else {
            return "Max leverage for \(market.pairName) is \(market.maxLeverage)x."
        }
        return nil
    }

    var isolatedMarginValidationIssue: String? {
        guard selectedMarket != nil else { return "Choose a market before updating isolated margin." }
        guard leverageMode == .isolated else {
            return "Switch margin mode to Isolated before changing isolated margin."
        }
        guard let amount = parsedIsolatedMarginAmount, amount > 0 else {
            return "Enter an isolated margin amount greater than 0."
        }
        guard hasAtMostSixDecimals(isolatedMarginText) else {
            return "Isolated margin amount supports up to 6 decimals."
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

    func loadAccount(address: String?) async {
        let normalized = address?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let normalized, !normalized.isEmpty else {
            accountAddress = nil
            accountState = nil
            accountStateMessage = nil
            isLoadingAccountState = false
            return
        }

        accountAddress = normalized
        isLoadingAccountState = true
        defer { isLoadingAccountState = false }

        do {
            accountState = try await info.fetchAccountState(address: normalized)
            accountStateMessage = nil
            webSocket.subscribe(.clearinghouseState(address: normalized))
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            accountState = nil
            accountStateMessage = error.localizedDescription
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
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            bookStatus = .offline
        }
    }

    func prefillLimitPrice(force: Bool = false) {
        guard force || priceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let price = selectedMarket?.markPrice else { return }
        priceText = formatInputPrice(price)
    }

    func clearSubmissionMessage() {
        submissionMessage = nil
    }

    func setOrderBookForTesting(_ book: OrderBook?) {
        orderBook = book
    }

    func updateLeverage(environment: HyperliquidEnvironment, walletState: WalletManager.State, exchange: ExchangeService) async {
        submissionMessage = nil

        guard environment == .testnet else {
            submissionMessage = "Switch to Testnet before updating leverage."
            return
        }
        guard case .agentReady = walletState else {
            submissionMessage = "Agent signing is not configured yet. Read-only addresses cannot update leverage."
            return
        }
        guard leverageValidationIssue == nil,
              let selectedMarket,
              let leverage = parsedLeverage
        else {
            submissionMessage = leverageValidationIssue ?? "Complete leverage settings first."
            return
        }

        isUpdatingLeverage = true
        defer { isUpdatingLeverage = false }

        do {
            let response = try await exchange.updateLeverage(
                assetID: selectedMarket.assetID,
                isCross: leverageMode.isCross,
                leverage: leverage
            )
            submissionMessage = "\(selectedMarket.pairName) \(leverageMode.title) \(leverage)x: \(response.userSummary)"
            await refreshAccountSnapshot()
        } catch {
            submissionMessage = error.localizedDescription
        }
    }

    func updateIsolatedMargin(environment: HyperliquidEnvironment, walletState: WalletManager.State, exchange: ExchangeService) async {
        submissionMessage = nil

        guard environment == .testnet else {
            submissionMessage = "Switch to Testnet before updating isolated margin."
            return
        }
        guard case .agentReady = walletState else {
            submissionMessage = "Agent signing is not configured yet. Read-only addresses cannot update isolated margin."
            return
        }
        guard isolatedMarginValidationIssue == nil,
              let selectedMarket,
              let amount = parsedIsolatedMarginAmount
        else {
            submissionMessage = isolatedMarginValidationIssue ?? "Complete isolated margin settings first."
            return
        }

        isUpdatingIsolatedMargin = true
        defer { isUpdatingIsolatedMargin = false }

        let signedAmount = isolatedMarginAdjustment == .add ? amount : -amount

        do {
            let response = try await exchange.updateIsolatedMargin(
                assetID: selectedMarket.assetID,
                amountUSDC: signedAmount
            )
            submissionMessage = "\(selectedMarket.pairName) \(isolatedMarginAdjustment.title) isolated margin: \(response.userSummary)"
            await refreshAccountSnapshot()
        } catch {
            submissionMessage = error.localizedDescription
        }
    }

    func submit(environment: HyperliquidEnvironment, walletState: WalletManager.State, exchange: ExchangeService) async {
        submissionMessage = nil

        guard environment == .testnet else {
            submissionMessage = "Switch to Testnet before trying order placement."
            return
        }
        guard case .agentReady = walletState else {
            submissionMessage = "Agent signing is not configured yet. Read-only addresses cannot place orders."
            return
        }
        guard validationIssue == nil,
              let selectedMarket,
              let price = effectivePrice,
              let size = parsedSize
        else {
            submissionMessage = validationIssue ?? "Complete the order ticket first."
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        let request = OrderRequest(
            coin: selectedMarket.coin,
            assetID: selectedMarket.assetID,
            isBuy: side == .buy,
            price: price,
            size: size,
            reduceOnly: orderKind.isTrigger ? true : reduceOnly,
            tif: orderKind == .market ? .ioc : tif,
            trigger: triggerOrderRequest
        )

        do {
            let response = try await exchange.placeOrders([request], grouping: orderKind.isTrigger ? "positionTpsl" : "na")
            submissionMessage = response.userSummary
            await refreshAccountSnapshot()
        } catch {
            submissionMessage = error.localizedDescription
        }
    }

    func blockingReason(environment: HyperliquidEnvironment, walletState: WalletManager.State) -> String? {
        if environment != .testnet {
            return "Trading is gated to Testnet until signing and QA are complete."
        }
        if case .agentReady = walletState {
            return validationIssue
        }
        return "Agent wallet signing is not ready. Current wallet state is read-only."
    }

    func leverageBlockingReason(environment: HyperliquidEnvironment, walletState: WalletManager.State) -> String? {
        if environment != .testnet {
            return "Leverage updates are gated to Testnet until live QA is complete."
        }
        if case .agentReady = walletState {
            return leverageValidationIssue
        }
        return "Agent wallet signing is not ready. Current wallet state is read-only."
    }

    func isolatedMarginBlockingReason(environment: HyperliquidEnvironment, walletState: WalletManager.State) -> String? {
        if environment != .testnet {
            return "Isolated margin updates are gated to Testnet until live QA is complete."
        }
        if case .agentReady = walletState {
            return isolatedMarginValidationIssue
        }
        return "Agent wallet signing is not ready. Current wallet state is read-only."
    }

    private func startOrderBookFeed(coin: String) {
        bookTask?.cancel()
        webSocket.disconnect()
        bookStatus = .connecting

        let stream = webSocket.connect()
        webSocket.subscribe(.l2Book(coin: coin))
        if let accountAddress {
            webSocket.subscribe(.clearinghouseState(address: accountAddress))
        }

        bookTask = Task { [weak self] in
            for await message in stream {
                guard !Task.isCancelled else { continue }
                if message.needsRESTSnapshotRefresh {
                    await self?.refreshSnapshotsAfterReconnect(coin: coin)
                } else if message.connectionEvent == .failed {
                    self?.bookStatus = .offline
                } else {
                    self?.applyOrderBook(message, coin: coin)
                    self?.applyAccountState(message)
                }
            }
        }
    }

    private var shouldEnforceMinimumOpeningNotional: Bool {
        !reduceOnly && !orderKind.isTrigger
    }

    private func refreshSnapshotsAfterReconnect(coin: String) async {
        guard selectedMarket?.coin == coin else { return }
        bookStatus = .connecting
        do {
            orderBook = try await info.fetchOrderBook(coin: coin)
            await refreshAccountSnapshot()
            bookStatus = .live
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            bookStatus = .offline
        }
    }

    private func applyOrderBook(_ message: WSMessage, coin: String) {
        guard let book = message.orderBook(), book.coin == coin else { return }
        orderBook = book
        bookStatus = .live
    }

    private func applyAccountState(_ message: WSMessage) {
        guard let accountAddress,
              let account = message.accountState(address: accountAddress)
        else { return }

        accountState = account
        accountStateMessage = nil
    }

    private func refreshAccountSnapshot() async {
        guard let accountAddress, !accountAddress.isEmpty else { return }

        do {
            accountState = try await info.fetchAccountState(address: accountAddress)
            accountStateMessage = nil
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            accountStateMessage = error.localizedDescription
        }
    }

    private func reduceOnlyPositionValidationIssue(market: PerpMarket, size: Double) -> String? {
        guard reduceOnly || orderKind.isTrigger else { return nil }
        guard accountState != nil else { return nil }

        let maxSize = abs(selectedPosition?.size ?? 0)
        guard maxSize > 0 else {
            let direction = side == .sell ? "long" : "short"
            return "No \(direction) \(market.pairName) position to reduce."
        }

        if side == .sell, (selectedPosition?.size ?? 0) <= 0 {
            return "Sell reduce-only can only reduce a long \(market.pairName) position."
        }

        if side == .buy, (selectedPosition?.size ?? 0) >= 0 {
            return "Buy reduce-only can only reduce a short \(market.pairName) position."
        }

        let tolerance = pow(10, -Double(max(market.szDecimals, 0))) / 2
        if size > maxSize + tolerance {
            let current = maxSize.formatted(.number.precision(.fractionLength(0...market.szDecimals)))
            return "Reduce-only size exceeds current \(market.pairName) position (\(current))."
        }

        return nil
    }

    private func parseDecimal(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
        guard !normalized.isEmpty else { return nil }
        return Double(normalized)
    }

    private func hasAtMostSixDecimals(_ text: String) -> Bool {
        hasAtMostDecimalPlaces(text, maxDecimals: 6)
    }

    private func hasAtMostDecimalPlaces(_ text: String, maxDecimals: Int) -> Bool {
        guard let normalized = normalizedDecimalText(text) else { return false }
        guard let decimalPlaces = decimalPlaces(in: normalized) else { return false }
        return decimalPlaces <= max(maxDecimals, 0)
    }

    private func pricePrecisionIssue(_ text: String, market: PerpMarket) -> String? {
        guard let normalized = normalizedDecimalText(text),
              let decimalPlaces = decimalPlaces(in: normalized)
        else {
            return "Enter a valid price."
        }

        let maxDecimals = max(6 - market.szDecimals, 0)
        if decimalPlaces > maxDecimals {
            return "Price supports up to \(maxDecimals) decimals for \(market.pairName)."
        }

        if !isIntegerDecimal(normalized), significantDigits(in: normalized) > 5 {
            return "Price supports up to 5 significant figures unless it is an integer."
        }

        return nil
    }

    private func roundedGeneratedPrice(_ price: Double, market: PerpMarket, side: OrderTicketSide) -> Double {
        guard price.isFinite, price > 0 else { return 0 }

        let decimalLimit = max(6 - market.szDecimals, 0)
        let sigFigureDecimals = priceDecimalPlacesForFiveSignificantFigures(price)
        let decimals = min(decimalLimit, sigFigureDecimals)
        let scale = pow(10, Double(decimals))
        let scaled = price * scale

        switch side {
        case .buy:
            return ceil(scaled - 1e-10) / scale
        case .sell:
            return floor(scaled + 1e-10) / scale
        }
    }

    private func priceDecimalPlacesForFiveSignificantFigures(_ price: Double) -> Int {
        guard price > 0 else { return 0 }
        let magnitude = floor(log10(price))
        return max(0, 4 - Int(magnitude))
    }

    private func normalizedDecimalText(_ text: String) -> String? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
        guard !normalized.isEmpty else { return nil }
        guard normalized.allSatisfy({ $0.isNumber || $0 == "." }) else { return nil }
        guard normalized.filter({ $0 == "." }).count <= 1 else { return nil }
        return normalized
    }

    private func decimalPlaces(in normalized: String) -> Int? {
        let pieces = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard pieces.count <= 2 else { return nil }
        guard pieces.allSatisfy({ !$0.isEmpty || pieces.count == 2 }) else { return nil }
        if pieces.count == 2 {
            let trimmedFraction = pieces[1].reversed().drop { $0 == "0" }
            return trimmedFraction.count
        }
        return 0
    }

    private func isIntegerDecimal(_ normalized: String) -> Bool {
        guard let decimalPlaces = decimalPlaces(in: normalized) else { return false }
        return decimalPlaces == 0
    }

    private func significantDigits(in normalized: String) -> Int {
        let body = normalized.replacingOccurrences(of: ".", with: "")
        let trimmedLeadingZeros = body.drop { $0 == "0" }
        return trimmedLeadingZeros.count
    }

    private func formatInputPrice(_ price: Double) -> String {
        price.formatted(.number.precision(.significantDigits(2...8)).grouping(.never))
    }

    private func openingSizeDelta(currentSize: Double, orderSize: Double) -> Double {
        if currentSize == 0 || currentSize.sign == orderSize.sign {
            return abs(orderSize)
        }
        return max(0, abs(orderSize) - abs(currentSize))
    }

    private func averageEntryPrice(
        currentSize: Double,
        currentEntryPrice: Double?,
        orderSize: Double,
        executionPrice: Double
    ) -> Double? {
        let postSize = currentSize + orderSize
        guard abs(postSize) > 1e-12 else { return nil }
        guard currentSize != 0, let currentEntryPrice else { return executionPrice }
        if currentSize.sign == orderSize.sign {
            let currentNotional = abs(currentSize) * currentEntryPrice
            let orderNotional = abs(orderSize) * executionPrice
            return (currentNotional + orderNotional) / abs(postSize)
        }
        if abs(orderSize) <= abs(currentSize) {
            return currentEntryPrice
        }
        return executionPrice
    }

    private func liquidationEstimate(
        market: PerpMarket,
        currentPosition: PerpPosition?,
        currentSize: Double,
        postSize: Double,
        postEntryPrice: Double?,
        postPositionNotional: Double,
        initialMarginRequired: Double,
        maintenanceMarginRequired: Double,
        maintenanceMarginRate: Double
    ) -> (price: Double?, note: String) {
        guard abs(postSize) > 1e-12 else {
            return (nil, "平仓后无仓位")
        }
        guard let postEntryPrice, maintenanceMarginRate > 0 else {
            return (currentPosition?.liquidationPrice, "等待官方保证金参数")
        }

        let marginAvailable: Double?
        let leverageType = (currentPosition?.leverage?.type ?? leverageMode.rawValue).lowercased()
        if leverageMode == .isolated || leverageType == "isolated" {
            let existingMargin = currentPosition?.marginUsed ?? 0
            let isolatedMargin = currentSize.sign == postSize.sign
                ? max(existingMargin + initialMarginRequired, postPositionNotional / Double(parsedLeverage ?? currentPosition?.leverage?.value ?? max(market.maxLeverage, 1)))
                : initialMarginRequired
            marginAvailable = isolatedMargin - maintenanceMarginRequired
        } else if let accountValue = accountState?.crossMarginSummary.accountValue ?? accountState?.marginSummary.accountValue {
            let currentNotional = abs(currentSize) * (currentPosition?.entryPrice ?? postEntryPrice)
            let currentMaintenance = market.maintenanceMargin(forNotional: currentNotional) ?? 0
            let existingCrossMaintenance = accountState?.crossMaintenanceMarginUsed ?? currentMaintenance
            let estimatedCrossMaintenance = max(0, existingCrossMaintenance - currentMaintenance + maintenanceMarginRequired)
            marginAvailable = accountValue - estimatedCrossMaintenance
        } else {
            return (currentPosition?.liquidationPrice, "连接账户后估算")
        }

        guard let marginAvailable else {
            return (currentPosition?.liquidationPrice, "等待账户保证金")
        }

        let side = postSize > 0 ? 1.0 : -1.0
        let positionSize = abs(postSize)
        let denominator = positionSize * (1 - maintenanceMarginRate * side)
        guard denominator > 0 else {
            return (currentPosition?.liquidationPrice, "保证金率异常")
        }

        let price = postEntryPrice - side * marginAvailable / denominator
        if price <= 0 {
            return (nil, "账户权益充足")
        }
        return (price, leverageMode == .isolated || leverageType == "isolated" ? "逐仓估算" : "全仓估算")
    }

    private var triggerOrderRequest: TriggerOrderRequest? {
        guard orderKind.isTrigger, let triggerPrice = parsedTriggerPrice else { return nil }
        return TriggerOrderRequest(
            triggerPrice: triggerPrice,
            isMarket: true,
            tpsl: orderKind == .takeProfit ? .takeProfit : .stopLoss
        )
    }

    func setAccountStateForTesting(_ state: AccountState?) {
        accountState = state
    }
}

enum OrderTicketSide: String, CaseIterable, Identifiable {
    case buy
    case sell

    var id: String { rawValue }

    var title: String {
        switch self {
        case .buy: return "Buy"
        case .sell: return "Sell"
        }
    }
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

    var isTrigger: Bool {
        self == .takeProfit || self == .stopLoss
    }
}

enum LeverageMode: String, CaseIterable, Identifiable {
    case cross
    case isolated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cross: return "Cross"
        case .isolated: return "Isolated"
        }
    }

    var isCross: Bool {
        self == .cross
    }
}

enum IsolatedMarginAdjustment: String, CaseIterable, Identifiable {
    case add
    case remove

    var id: String { rawValue }

    var title: String {
        switch self {
        case .add: return "Add"
        case .remove: return "Remove"
        }
    }
}

nonisolated struct OrderBookFillEstimate: Hashable {
    let requestedSize: Double
    let filledSize: Double
    let averagePrice: Double?
    let slippageFraction: Double?
    let limitPrice: Double?

    init(
        side: OrderTicketSide,
        requestedSize: Double,
        levels: [BookLevel],
        referencePrice: Double?,
        limitPrice: Double?
    ) {
        self.requestedSize = requestedSize
        self.limitPrice = limitPrice

        guard requestedSize > 0 else {
            filledSize = 0
            averagePrice = nil
            slippageFraction = nil
            return
        }

        var remaining = requestedSize
        var filled = 0.0
        var notional = 0.0

        for level in levels where remaining > 0 {
            guard level.price > 0, level.size > 0 else { continue }
            if let limitPrice {
                switch side {
                case .buy where level.price > limitPrice:
                    remaining = 0
                    continue
                case .sell where level.price < limitPrice:
                    remaining = 0
                    continue
                default:
                    break
                }
            }

            let take = min(remaining, level.size)
            filled += take
            notional += take * level.price
            remaining -= take
        }

        filledSize = filled
        averagePrice = filled > 0 ? notional / filled : nil

        if let averagePrice, let referencePrice, referencePrice > 0 {
            switch side {
            case .buy:
                slippageFraction = (averagePrice - referencePrice) / referencePrice
            case .sell:
                slippageFraction = (referencePrice - averagePrice) / referencePrice
            }
        } else {
            slippageFraction = nil
        }
    }

    var fillFraction: Double {
        guard requestedSize > 0 else { return 0 }
        return min(max(filledSize / requestedSize, 0), 1)
    }

    var isFullyCovered: Bool {
        filledSize >= requestedSize - 1e-12
    }
}

nonisolated struct OrderRiskEstimate: Hashable {
    let openingNotional: Double
    let initialMarginRequired: Double?
    let postPositionNotional: Double
    let maintenanceMarginRequired: Double?
    let maintenanceMarginRate: Double?
    let maxLeverageAtTier: Int?
    let liquidationPrice: Double?
    let liquidationNote: String
}
