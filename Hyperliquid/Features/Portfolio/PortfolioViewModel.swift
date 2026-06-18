//
//  PortfolioViewModel.swift
//  Hyperliquid
//
//  Loads read-only account state for a pasted Hyperliquid address.
//

import Foundation
import Combine

@MainActor
final class PortfolioViewModel: ObservableObject {
    @Published private(set) var phase: LoadPhase<PortfolioData> = .idle
    @Published private(set) var liveStatus: LiveMarketStatus = .offline
    @Published private(set) var cancellingOrderID: Int64?
    @Published private(set) var cancelMessage: String?
    @Published private(set) var modifyingOrderID: Int64?
    @Published private(set) var modifyMessage: String?
    @Published private(set) var closingPositionCoin: String?
    @Published private(set) var closePositionMessage: String?

    private let info: any HyperliquidInfoProviding
    private let webSocket: any HyperliquidWebSocketProviding
    private var liveTask: Task<Void, Never>?

    init(
        info: any HyperliquidInfoProviding = InfoService(),
        webSocket: any HyperliquidWebSocketProviding = HyperliquidWebSocket()
    ) {
        self.info = info
        self.webSocket = webSocket
    }

    deinit {
        liveTask?.cancel()
        webSocket.disconnect()
    }

    func load(address: String?) async {
        guard let address, !address.isEmpty else {
            stopLiveFeeds()
            phase = .idle
            return
        }

        phase = .loading
        do {
            async let account = info.fetchAccountState(address: address)
            async let openOrders = info.fetchOpenOrders(address: address)
            async let fills = info.fetchUserFills(address: address)
            phase = .loaded(
                try await PortfolioData(
                    account: account,
                    openOrders: openOrders,
                    fills: fills
                )
            )
            startLiveFeeds(address: address)
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            stopLiveFeeds()
            phase = .failed(error.localizedDescription)
        }
    }

    func cancelOpenOrder(
        _ order: OpenOrder,
        environment: HyperliquidEnvironment,
        walletState: WalletManager.State,
        exchange: ExchangeService
    ) async {
        cancelMessage = nil

        guard environment == .testnet else {
            cancelMessage = "撤单写入仍限制在 Testnet。"
            return
        }
        guard case .agentReady = walletState else {
            cancelMessage = "Agent wallet signing is not ready; cannot cancel orders."
            return
        }
        guard cancellingOrderID == nil else { return }
        guard let oid = Int(exactly: order.orderID) else {
            cancelMessage = "Order id is outside the supported range."
            return
        }

        cancellingOrderID = order.orderID
        defer { cancellingOrderID = nil }

        do {
            let markets = try await info.fetchPerpMarkets()
            guard let market = markets.first(where: { $0.coin == order.coin }) else {
                cancelMessage = "Could not resolve \(order.coin) to a Hyperliquid asset id."
                return
            }

            let response = try await exchange.cancelOrders([(assetID: market.assetID, oid: oid)])
            cancelMessage = response.userSummary
            removeOpenOrder(orderID: order.orderID)
        } catch {
            cancelMessage = error.localizedDescription
        }
    }

    func modifyOpenOrder(
        _ order: OpenOrder,
        priceText: String,
        sizeText: String,
        tif: TimeInForce,
        environment: HyperliquidEnvironment,
        walletState: WalletManager.State,
        exchange: ExchangeService
    ) async -> Bool {
        modifyMessage = nil

        guard environment == .testnet else {
            modifyMessage = "改单写入仍限制在 Testnet。"
            return false
        }
        guard case .agentReady = walletState else {
            modifyMessage = "Agent wallet signing is not ready; cannot modify orders."
            return false
        }
        guard modifyingOrderID == nil else { return false }
        guard let oid = Int(exactly: order.orderID) else {
            modifyMessage = "Order id is outside the supported range."
            return false
        }
        guard let price = parseDecimal(priceText), price > 0 else {
            modifyMessage = "Enter a modified price greater than 0."
            return false
        }
        guard let size = parseDecimal(sizeText), size > 0 else {
            modifyMessage = "Enter a modified size greater than 0."
            return false
        }
        guard order.side != .unknown else {
            modifyMessage = "Cannot modify an order with unknown side."
            return false
        }

        modifyingOrderID = order.orderID
        defer { modifyingOrderID = nil }

        do {
            let markets = try await info.fetchPerpMarkets()
            guard let market = markets.first(where: { $0.coin == order.coin }) else {
                modifyMessage = "Could not resolve \(order.coin) to a Hyperliquid asset id."
                return false
            }

            let request = ModifyOrderRequest(
                oid: oid,
                order: OrderRequest(
                    coin: market.coin,
                    assetID: market.assetID,
                    isBuy: order.side == .buy,
                    price: price,
                    size: size,
                    reduceOnly: order.reduceOnly,
                    tif: tif
                )
            )
            let response = try await exchange.modifyOrders([request])
            modifyMessage = response.userSummary
            replaceOpenOrder(order, price: price, size: size)
            return true
        } catch {
            modifyMessage = error.localizedDescription
            return false
        }
    }

    func closePosition(
        _ position: PerpPosition,
        environment: HyperliquidEnvironment,
        walletState: WalletManager.State,
        exchange: ExchangeService
    ) async {
        closePositionMessage = nil

        guard environment == .testnet else {
            closePositionMessage = "平仓写入仍限制在 Testnet。"
            return
        }
        guard case .agentReady = walletState else {
            closePositionMessage = "Agent wallet signing is not ready; cannot close positions."
            return
        }
        guard closingPositionCoin == nil else { return }

        let size = abs(position.size)
        guard size > 0 else {
            closePositionMessage = "Position size is already zero."
            return
        }

        closingPositionCoin = position.coin
        defer { closingPositionCoin = nil }

        do {
            let markets = try await info.fetchPerpMarkets()
            guard let market = markets.first(where: { $0.coin == position.coin }) else {
                closePositionMessage = "Could not resolve \(position.coin) to a Hyperliquid asset id."
                return
            }
            guard let referencePrice = closeReferencePrice(position: position, market: market) else {
                closePositionMessage = "Could not resolve a live price for \(position.coin)."
                return
            }

            let closingBuy = position.size < 0
            let slippageMultiplier = closingBuy ? 1.01 : 0.99
            let request = OrderRequest(
                coin: market.coin,
                assetID: market.assetID,
                isBuy: closingBuy,
                price: max(referencePrice * slippageMultiplier, 0),
                size: size,
                reduceOnly: true,
                tif: .ioc
            )

            let response = try await exchange.placeOrders([request])
            closePositionMessage = response.userSummary
        } catch {
            closePositionMessage = error.localizedDescription
        }
    }

    private func startLiveFeeds(address: String) {
        liveTask?.cancel()
        webSocket.disconnect()
        liveStatus = .connecting

        let stream = webSocket.connect()
        webSocket.subscribe(.clearinghouseState(address: address))
        webSocket.subscribe(.openOrders(address: address))
        webSocket.subscribe(.userFills(address: address))

        liveTask = Task { [weak self] in
            for await message in stream {
                guard !Task.isCancelled else { continue }
                if message.needsRESTSnapshotRefresh {
                    await self?.refreshSnapshotAfterReconnect(address: address)
                } else if message.connectionEvent == .failed {
                    self?.liveStatus = .offline
                } else {
                    self?.applyLiveMessage(message, address: address)
                }
            }
        }
    }

    private func refreshSnapshotAfterReconnect(address: String) async {
        guard case .loaded = phase else { return }
        liveStatus = .connecting
        do {
            async let account = info.fetchAccountState(address: address)
            async let openOrders = info.fetchOpenOrders(address: address)
            async let fills = info.fetchUserFills(address: address)
            phase = .loaded(
                try await PortfolioData(
                    account: account,
                    openOrders: openOrders,
                    fills: fills
                )
            )
            liveStatus = .live
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            liveStatus = .offline
        }
    }

    private func stopLiveFeeds() {
        liveTask?.cancel()
        liveTask = nil
        webSocket.disconnect()
        liveStatus = .offline
    }

    private func applyLiveMessage(_ message: WSMessage, address: String) {
        guard case .loaded(var data) = phase else { return }

        if let account = message.accountState(address: address) {
            data.account = account
        } else if let orders = message.openOrders() {
            data.openOrders = orders
        } else if let fillsUpdate = message.userFills() {
            if fillsUpdate.isSnapshot {
                data.fills = fillsUpdate.fills
            } else {
                data.fills = Array((fillsUpdate.fills + data.fills).uniqued().prefix(2_000))
            }
        } else {
            return
        }

        liveStatus = .live
        phase = .loaded(data)
    }

    private func removeOpenOrder(orderID: Int64) {
        guard case .loaded(var data) = phase else { return }
        data.openOrders.removeAll { $0.orderID == orderID }
        phase = .loaded(data)
    }

    private func replaceOpenOrder(_ order: OpenOrder, price: Double, size: Double) {
        guard case .loaded(var data) = phase,
              let index = data.openOrders.firstIndex(where: { $0.orderID == order.orderID })
        else { return }

        data.openOrders[index] = OpenOrder(
            coin: order.coin,
            side: order.side,
            limitPrice: price,
            size: size,
            originalSize: order.originalSize,
            reduceOnly: order.reduceOnly,
            orderID: order.orderID,
            timestamp: order.timestamp
        )
        phase = .loaded(data)
    }

    private func closeReferencePrice(position: PerpPosition, market: PerpMarket) -> Double? {
        if let mark = market.markPrice, mark > 0 { return mark }
        if let mid = market.midPrice, mid > 0 { return mid }
        if let value = position.positionValue, abs(position.size) > 0 {
            return abs(value / position.size)
        }
        return position.entryPrice
    }

    private func parseDecimal(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
        guard !normalized.isEmpty else { return nil }
        return Double(normalized)
    }
}

private extension Array where Element == UserFill {
    func uniqued() -> [UserFill] {
        var seen = Set<String>()
        return filter { seen.insert($0.id).inserted }
    }
}
