//
//  MarketsViewModel.swift
//  Hyperliquid
//
//  Drives the Markets list off the read-only `info` endpoint. This is the
//  first real, live wiring in the app — it talks to mainnet with no auth.
//

import Foundation
import Combine

@MainActor
final class MarketsViewModel: ObservableObject {
    @Published private(set) var phase: LoadPhase<[PerpMarket]> = .idle
    @Published private(set) var liveStatus: LiveMarketStatus = .offline
    @Published var searchText: String = ""
    @Published var searchMode: MarketSearchMode = .all
    @Published var selectedCategory: MarketCategory = .all
    @Published var sort: MarketSort = .volume
    @Published private(set) var favoriteMarketIDs: Set<String> = []

    private let info: any HyperliquidInfoProviding
    private let webSocket: any HyperliquidWebSocketProviding
    private var liveTask: Task<Void, Never>?
    private var retryAfterCancellationTask: Task<Void, Never>?

    init(
        info: any HyperliquidInfoProviding = InfoService(),
        webSocket: any HyperliquidWebSocketProviding = HyperliquidWebSocket()
    ) {
        self.info = info
        self.webSocket = webSocket
        self.favoriteMarketIDs = Self.loadFavorites()
    }

    deinit {
        liveTask?.cancel()
        retryAfterCancellationTask?.cancel()
        webSocket.disconnect()
    }

    var filteredMarkets: [PerpMarket] {
        guard case .loaded(let markets) = phase else { return [] }
        let categoryFiltered: [PerpMarket]
        if selectedCategory == .favorites {
            categoryFiltered = markets.filter { favoriteMarketIDs.contains($0.id) }
        } else {
            categoryFiltered = markets.filter { selectedCategory.includes($0) }
        }
        let searched = applySearch(categoryFiltered)
        return searched.sorted { sort.compare($0, $1) }
    }

    func isFavorite(_ market: PerpMarket) -> Bool {
        favoriteMarketIDs.contains(market.id)
    }

    func toggleFavorite(_ market: PerpMarket) {
        if favoriteMarketIDs.contains(market.id) {
            favoriteMarketIDs.remove(market.id)
        } else {
            favoriteMarketIDs.insert(market.id)
        }
        Self.saveFavorites(favoriteMarketIDs)
    }

    func load() async {
        if case .loading = phase { return }
        retryAfterCancellationTask?.cancel()
        phase = .loading
        do {
            let markets = try await info.fetchMarkets()
            phase = .loaded(markets)
            startLivePrices()
        } catch is CancellationError {
            phase = .idle
            return
        } catch let error as URLError where error.code == .cancelled {
            phase = .idle
            scheduleRetryAfterCancellation()
            return
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func scheduleRetryAfterCancellation() {
        retryAfterCancellationTask?.cancel()
        retryAfterCancellationTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await self?.retryLoadAfterCancellation()
        }
    }

    private func retryLoadAfterCancellation() async {
        retryAfterCancellationTask = nil
        await load()
    }

    private func startLivePrices() {
        liveTask?.cancel()
        webSocket.disconnect()
        liveStatus = .connecting

        let stream = webSocket.connect()
        webSocket.subscribe(.allMids)

        liveTask = Task { [weak self] in
            for await message in stream {
                guard !Task.isCancelled else { continue }
                if message.needsRESTSnapshotRefresh {
                    await self?.refreshSnapshotAfterReconnect()
                } else if message.connectionEvent == .failed {
                    self?.liveStatus = .offline
                } else if let mids = message.allMids() {
                    self?.applyLiveMids(mids)
                }
            }
        }
    }

    private func refreshSnapshotAfterReconnect() async {
        guard case .loaded = phase else { return }
        liveStatus = .connecting
        do {
            let markets = try await info.fetchMarkets()
            phase = .loaded(markets)
            liveStatus = .live
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            liveStatus = .offline
        }
    }

    private func applyLiveMids(_ mids: [String: Double]) {
        guard case .loaded(let markets) = phase else { return }

        let updated = markets.map { market in
            guard let liveMid = mids[market.coin] else { return market }
            var market = market
            let previous = market.markPrice ?? market.midPrice
            market.midPrice = liveMid
            market.markPrice = liveMid

            if let previous {
                if liveMid > previous {
                    market.priceMove = .up
                } else if liveMid < previous {
                    market.priceMove = .down
                } else {
                    market.priceMove = .unchanged
                }
            }
            return market
        }

        liveStatus = .live
        phase = .loaded(updated)
    }

    private func applySearch(_ markets: [PerpMarket]) -> [PerpMarket] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return markets }

        switch searchMode {
        case .strict:
            return markets.filter {
                $0.coin.localizedCaseInsensitiveCompare(query) == .orderedSame ||
                $0.displayName.localizedCaseInsensitiveCompare(query) == .orderedSame ||
                $0.baseSymbol.localizedCaseInsensitiveCompare(query) == .orderedSame
            }
        case .all:
            return markets.filter {
                [
                    $0.coin,
                    $0.displayName,
                    $0.pairName,
                    $0.baseSymbol,
                    $0.quoteSymbol ?? "",
                    $0.kind.title
                ]
                .joined(separator: " ")
                .localizedCaseInsensitiveContains(query)
            }
        }
    }

    private static func loadFavorites() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: "hl_favorite_market_ids") ?? [])
    }

    private static func saveFavorites(_ favorites: Set<String>) {
        UserDefaults.standard.set(Array(favorites).sorted(), forKey: "hl_favorite_market_ids")
    }
}

enum MarketSearchMode: String, CaseIterable, Identifiable {
    case strict
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .strict: return "严格"
        case .all: return "所有"
        }
    }
}

enum MarketCategory: String, CaseIterable, Identifiable {
    case all
    case favorites
    case perps
    case spot
    case crypto
    case indices
    case ai
    case tradFi
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "所有"
        case .favorites: return "★ 收藏"
        case .perps: return "合约"
        case .spot: return "现货"
        case .crypto: return "加密货币"
        case .indices: return "指数"
        case .ai: return "AI"
        case .tradFi: return "传统金融"
        case .other: return "其他"
        }
    }

    func includes(_ market: PerpMarket) -> Bool {
        switch self {
        case .all, .favorites:
            return true
        case .perps:
            return market.isPerp
        case .spot:
            return market.isSpot
        case .crypto:
            return market.category == .crypto
        case .indices:
            return market.category == .indices
        case .ai:
            return market.category == .ai
        case .tradFi:
            return market.category == .tradFi
        case .other:
            return market.category == .other
        }
    }
}

enum MarketSort: String, CaseIterable, Identifiable {
    case volume
    case openInterest
    case price
    case change

    var id: String { rawValue }

    var title: String {
        switch self {
        case .volume: return "成交量"
        case .openInterest: return "合约持仓量"
        case .price: return "最后价格"
        case .change: return "24小时变化"
        }
    }

    func compare(_ lhs: PerpMarket, _ rhs: PerpMarket) -> Bool {
        switch self {
        case .volume:
            return (lhs.dayVolume ?? 0) > (rhs.dayVolume ?? 0)
        case .openInterest:
            return (lhs.openInterest ?? 0) > (rhs.openInterest ?? 0)
        case .price:
            return (lhs.markPrice ?? 0) > (rhs.markPrice ?? 0)
        case .change:
            return (lhs.dayChangeFraction ?? -.infinity) > (rhs.dayChangeFraction ?? -.infinity)
        }
    }
}

enum LiveMarketStatus: Equatable {
    case offline
    case connecting
    case live

    var title: String {
        switch self {
        case .offline: return "Offline"
        case .connecting: return "Connecting"
        case .live: return "Live"
        }
    }

    var systemImage: String {
        switch self {
        case .offline: return "wifi.slash"
        case .connecting: return "antenna.radiowaves.left.and.right"
        case .live: return "bolt.fill"
        }
    }
}
