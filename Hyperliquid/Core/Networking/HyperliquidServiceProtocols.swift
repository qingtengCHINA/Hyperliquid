//
//  HyperliquidServiceProtocols.swift
//  Hyperliquid
//
//  Narrow protocols for feature view models. Production code uses InfoService
//  and HyperliquidWebSocket; tests inject deterministic fakes.
//

import Foundation

nonisolated protocol HyperliquidInfoProviding: AnyObject {
    func fetchMarkets() async throws -> [PerpMarket]
    func fetchPerpMarkets() async throws -> [PerpMarket]
    func fetchSpotMarkets() async throws -> [PerpMarket]
    func fetchPerpCategories() async throws -> [String: String]
    func fetchAllMids() async throws -> [String: Double]
    func fetchOrderBook(coin: String) async throws -> OrderBook
    func fetchCandles(coin: String, interval: CandleInterval, endTime: Date) async throws -> [Candle]
    func fetchAccountState(address: String) async throws -> AccountState
    func fetchClearinghouseState(address: String) async throws -> [String: Any]
    func fetchOpenOrders(address: String) async throws -> [OpenOrder]
    func fetchUserFills(address: String) async throws -> [UserFill]
}

extension HyperliquidInfoProviding {
    func fetchCandles(
        coin: String,
        interval: CandleInterval
    ) async throws -> [Candle] {
        try await fetchCandles(coin: coin, interval: interval, endTime: Date())
    }
}

nonisolated protocol HyperliquidWebSocketProviding: AnyObject {
    func connect() -> AsyncStream<WSMessage>
    func subscribe(_ subscription: WSSubscription)
    func unsubscribe(_ subscription: WSSubscription)
    func disconnect()
}
