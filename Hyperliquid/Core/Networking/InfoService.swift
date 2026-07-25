//
//  InfoService.swift
//  Hyperliquid
//
//  Read-only access to the public `info` POST endpoint. No auth required.
//  Every request is `{"type": "<request>", ...}` JSON; responses vary by type.
//
//  Docs: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/info-endpoint
//

import Foundation

actor InfoService {
    private let environment: HyperliquidEnvironment
    private let session: URLSession

    init(environment: HyperliquidEnvironment = .mainnet, session: URLSession = .shared) {
        self.environment = environment
        self.session = session
    }

    // MARK: - Public reads

    /// Full market universe used by the Markets browser: perps + spot pairs from official metadata.
    func fetchMarkets() async throws -> [PerpMarket] {
        async let perps = fetchPerpMarkets()
        async let spots = fetchSpotMarkets()
        return try await perps + spots
    }

    /// Perp universe metadata + live asset contexts, merged into `PerpMarket`s.
    /// Also fetches official per-coin categories from `perpConciseAnnotations`
    /// so the Markets list can be grouped by real asset class (indices, AI, …)
    /// instead of a hardcoded symbol list.
    func fetchPerpMarkets() async throws -> [PerpMarket] {
        let raw = try await postJSONArray(["type": "metaAndAssetCtxs"])

        // Response is a 2-tuple: [ { universe: [...] }, [assetCtx, ...] ].
        guard raw.count == 2,
              let meta = raw[0] as? [String: Any],
              let universe = meta["universe"] as? [[String: Any]],
              let ctxs = raw[1] as? [[String: Any]]
        else {
            throw HyperliquidError.decoding("Unexpected metaAndAssetCtxs shape")
        }

        let marginTiersByID = parseMarginTables(meta["marginTables"])

        // Best-effort fetch of official per-coin categories; tolerate failure
        // so a transient annotation endpoint error never blocks the market list.
        let categories = (try? await fetchPerpCategories()) ?? [:]

        return universe.enumerated().map { index, asset in
            let ctx = index < ctxs.count ? ctxs[index] : [:]
            let name = asset["name"] as? String ?? "?"
            let marginTableID = asset.int("marginTableId")
            return PerpMarket(
                coin: name,
                displayName: name,
                baseSymbol: name,
                quoteSymbol: "USDC",
                kind: .perp,
                assetID: index,
                maxLeverage: asset["maxLeverage"] as? Int ?? 0,
                szDecimals: asset["szDecimals"] as? Int ?? 0,
                marginTableID: marginTableID,
                marginTiers: marginTableID.flatMap { marginTiersByID[$0] } ?? [],
                isDelisted: asset["isDelisted"] as? Bool ?? false,
                isCanonical: nil,
                category: PerpCategory(rawAPIValue: categories[name]),
                markPrice: ctx.double("markPx"),
                midPrice: ctx.double("midPx"),
                prevDayPrice: ctx.double("prevDayPx"),
                openInterest: ctx.double("openInterest"),
                dayVolume: ctx.double("dayNtlVlm"),
                funding: ctx.double("funding")
            )
        }
    }

    /// Official per-coin category mapping from `perpConciseAnnotations`.
    /// Returns a `[coin: categoryString]` lookup; failures are tolerated
    /// (the caller falls back to `.crypto` for missing entries).
    func fetchPerpCategories() async throws -> [String: String] {
        let raw = try await postJSONArray(["type": "perpConciseAnnotations"])
        // Response: [["BTC", {"category": "other", "keywords": [...]}], ...]
        var result: [String: String] = [:]
        for entry in raw {
            guard let pair = entry as? [Any], pair.count == 2,
                  let coin = pair[0] as? String,
                  let annotation = pair[1] as? [String: Any] else { continue }
            if let category = annotation["category"] as? String {
                result[coin] = category
            }
        }
        return result
    }

    /// Spot universe metadata + live spot contexts. Spot `coin` must remain the official API key
    /// (`PURR/USDC`, `@1`, ...); display names are resolved through the token table when possible.
    func fetchSpotMarkets() async throws -> [PerpMarket] {
        let payload: [String: Any] = ["type": "spotMetaAndAssetCtxs"]
        let raw = try await postJSONArray(payload)

        guard raw.count == 2,
              let meta = raw[0] as? [String: Any],
              let universe = meta["universe"] as? [[String: Any]],
              let tokens = meta["tokens"] as? [[String: Any]],
              let ctxs = raw[1] as? [[String: Any]]
        else {
            throw HyperliquidError.decoding("Unexpected spotMetaAndAssetCtxs shape")
        }

        let tokenByIndex = tokens.reduce(into: [Int: [String: Any]]()) { result, token in
            guard let index = token.int("index") else { return }
            result[index] = token
        }
        let ctxByCoin = ctxs.reduce(into: [String: [String: Any]]()) { result, ctx in
            guard let coin = ctx["coin"] as? String else { return }
            result[coin] = ctx
        }

        return universe.compactMap { asset in
            guard let apiCoin = asset["name"] as? String,
                  let assetID = asset.int("index")
            else { return nil }

            let tokenIndexes = asset["tokens"] as? [Int] ?? []
            let baseToken = tokenIndexes.first.flatMap { tokenByIndex[$0] }
            let quoteToken = tokenIndexes.dropFirst().first.flatMap { tokenByIndex[$0] }
            let base = baseToken?["name"] as? String
            let quote = quoteToken?["name"] as? String
            let display = spotDisplayName(apiCoin: apiCoin, base: base, quote: quote)
            let ctx = ctxByCoin[apiCoin] ?? [:]

            return PerpMarket(
                coin: apiCoin,
                displayName: display,
                baseSymbol: base ?? apiCoin,
                quoteSymbol: quote,
                kind: .spot,
                assetID: assetID,
                maxLeverage: 1,
                szDecimals: baseToken?.int("szDecimals") ?? 0,
                marginTableID: nil,
                marginTiers: [],
                isDelisted: false,
                isCanonical: asset["isCanonical"] as? Bool,
                category: .crypto,
                markPrice: ctx.double("markPx"),
                midPrice: ctx.double("midPx"),
                prevDayPrice: ctx.double("prevDayPx"),
                openInterest: nil,
                dayVolume: ctx.double("dayNtlVlm"),
                funding: nil
            )
        }
    }

    /// Current mid prices for every coin, keyed by symbol.
    func fetchAllMids() async throws -> [String: Double] {
        let payload: [String: Any] = ["type": "allMids"]
        let dict = try await postJSONObject(payload)
        return dict.compactMapValues { ($0 as? String).flatMap(Double.init) }
    }

    /// Current L2 order book snapshot for a coin.
    func fetchOrderBook(coin: String) async throws -> OrderBook {
        let payload: [String: Any] = ["type": "l2Book", "coin": coin]
        let dict = try await postJSONObject(payload)
        guard let book = OrderBook(json: dict) else {
            throw HyperliquidError.decoding("Unexpected l2Book shape")
        }
        return book
    }

    /// Historical candle snapshot for a coin and interval.
    func fetchCandles(
        coin: String,
        interval: CandleInterval,
        endTime: Date = Date()
    ) async throws -> [Candle] {
        let endMilliseconds = Int64(endTime.timeIntervalSince1970 * 1_000)
        let startMilliseconds = endMilliseconds - interval.defaultLookbackMilliseconds
        let payload: [String: Any] = [
            "type": "candleSnapshot",
            "req": [
                "coin": coin,
                "interval": interval.rawValue,
                "startTime": startMilliseconds,
                "endTime": endMilliseconds
            ]
        ]
        let raw = try await postJSONArray(payload)
        return raw.compactMap { ($0 as? [String: Any]).flatMap(Candle.init(json:)) }
    }

    /// Full account state (margin summary, positions) for an address.
    func fetchAccountState(address: String) async throws -> AccountState {
        let raw = try await fetchClearinghouseState(address: address)
        guard let state = AccountState(address: address, json: raw) else {
            throw HyperliquidError.decoding("Unexpected clearinghouseState shape")
        }
        return state
    }

    /// Full account state (margin summary, positions) for an address.
    /// Kept raw for diagnostics while typed account models evolve.
    func fetchClearinghouseState(address: String) async throws -> [String: Any] {
        let payload: [String: Any] = ["type": "clearinghouseState", "user": address]
        return try await postJSONObject(payload)
    }

    /// Current open orders for an address.
    func fetchOpenOrders(address: String) async throws -> [OpenOrder] {
        let payload: [String: Any] = ["type": "openOrders", "user": address]
        let raw = try await postJSONArray(payload)
        return raw.compactMap { ($0 as? [String: Any]).flatMap(OpenOrder.init(json:)) }
    }

    /// Recent user fills for an address.
    func fetchUserFills(address: String) async throws -> [UserFill] {
        let payload: [String: Any] = ["type": "userFills", "user": address]
        let raw = try await postJSONArray(payload)
        return raw.compactMap { ($0 as? [String: Any]).flatMap(UserFill.init(json:)) }
    }

    // MARK: - Transport

    private func makeRequest(_ body: [String: Any]) throws -> URLRequest {
        var request = URLRequest(url: environment.infoURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    private func performData(_ body: [String: Any]) async throws -> Data {
        let (data, response) = try await session.data(for: try makeRequest(body))
        guard let http = response as? HTTPURLResponse else {
            throw HyperliquidError.transport("No HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw HyperliquidError.http(status: http.statusCode,
                                        message: String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    private func postJSONObject(_ body: [String: Any]) async throws -> [String: Any] {
        let data = try await performData(body)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw HyperliquidError.decoding("Expected JSON object")
        }
        return obj
    }

    private func postJSONArray(_ body: [String: Any]) async throws -> [Any] {
        let data = try await performData(body)
        guard let arr = try JSONSerialization.jsonObject(with: data) as? [Any] else {
            throw HyperliquidError.decoding("Expected JSON array")
        }
        return arr
    }
}

nonisolated extension InfoService: HyperliquidInfoProviding {}

nonisolated private func spotDisplayName(apiCoin: String, base: String?, quote: String?) -> String {
    if let base, let quote {
        return "\(base)/\(quote)"
    }
    return apiCoin
}

nonisolated private func parseMarginTables(_ raw: Any?) -> [Int: [MarginTier]] {
    guard let tables = raw as? [[Any]] else { return [:] }

    return tables.reduce(into: [Int: [MarginTier]]()) { result, item in
        guard item.count == 2,
              let id = coerceInt(item[0]),
              let table = item[1] as? [String: Any],
              let tiersJSON = table["marginTiers"] as? [[String: Any]]
        else { return }

        let tiers = tiersJSON.compactMap { tier -> MarginTier? in
            guard let lowerBound = tier.double("lowerBound"),
                  let maxLeverage = tier.int("maxLeverage")
            else { return nil }
            return MarginTier(lowerBound: lowerBound, maxLeverage: maxLeverage)
        }
        result[id] = tiers.sorted { $0.lowerBound < $1.lowerBound }
    }
}

nonisolated private func coerceInt(_ value: Any) -> Int? {
    if let int = value as? Int { return int }
    if let int64 = value as? Int64 { return Int(int64) }
    if let double = value as? Double { return Int(double) }
    if let string = value as? String { return Int(string) }
    return nil
}

private extension Dictionary where Key == String, Value == Any {
    /// Hyperliquid returns most numbers as strings; coerce defensively.
    nonisolated func double(_ key: String) -> Double? {
        if let d = self[key] as? Double { return d }
        if let i = self[key] as? Int { return Double(i) }
        if let i = self[key] as? Int64 { return Double(i) }
        if let s = self[key] as? String { return Double(s) }
        return nil
    }

    nonisolated func int(_ key: String) -> Int? {
        if let i = self[key] as? Int { return i }
        if let i = self[key] as? Int64 { return Int(i) }
        if let d = self[key] as? Double { return Int(d) }
        if let s = self[key] as? String { return Int(s) }
        return nil
    }

    nonisolated func int64(_ key: String) -> Int64? {
        if let i = self[key] as? Int64 { return i }
        if let i = self[key] as? Int { return Int64(i) }
        if let d = self[key] as? Double { return Int64(d) }
        if let s = self[key] as? String { return Int64(s) }
        return nil
    }

    nonisolated func bool(_ key: String) -> Bool? {
        if let bool = self[key] as? Bool { return bool }
        if let int = self[key] as? Int { return int != 0 }
        if let string = self[key] as? String { return Bool(string) }
        return nil
    }
}

extension OrderBook {
    nonisolated init?(json: [String: Any]) {
        guard let coin = json["coin"] as? String,
              let sides = json["levels"] as? [[[String: Any]]],
              sides.count == 2
        else { return nil }

        self.init(
            coin: coin,
            bids: sides[0].compactMap(BookLevel.init(json:)),
            asks: sides[1].compactMap(BookLevel.init(json:))
        )
    }
}

extension BookLevel {
    nonisolated init?(json: [String: Any]) {
        guard let price = json.double("px"),
              let size = json.double("sz"),
              let orderCount = json.int("n")
        else { return nil }

        self.init(price: price, size: size, orderCount: orderCount)
    }
}

extension Candle {
    nonisolated init?(json: [String: Any]) {
        guard let startTime = json.int64("t"),
              let endTime = json.int64("T"),
              let coin = json["s"] as? String,
              let rawInterval = json["i"] as? String,
              let interval = CandleInterval(rawValue: rawInterval),
              let open = json.double("o"),
              let close = json.double("c"),
              let high = json.double("h"),
              let low = json.double("l"),
              let volume = json.double("v"),
              let tradeCount = json.int("n")
        else { return nil }

        self.init(
            startTime: startTime,
            endTime: endTime,
            coin: coin,
            interval: interval,
            open: open,
            close: close,
            high: high,
            low: low,
            volume: volume,
            tradeCount: tradeCount
        )
    }
}

extension RecentTrade {
    nonisolated init?(json: [String: Any]) {
        guard let time = json.int64("time"),
              let coin = json["coin"] as? String,
              let rawSide = json["side"] as? String,
              let price = json.double("px"),
              let size = json.double("sz")
        else { return nil }

        self.init(
            time: time,
            tradeID: json.int64("tid"),
            coin: coin,
            side: TradeSide(rawValue: rawSide) ?? .unknown,
            price: price,
            size: size
        )
    }
}

extension AccountState {
    nonisolated init?(address: String, json: [String: Any]) {
        guard let marginJSON = json["marginSummary"] as? [String: Any],
              let crossMarginJSON = json["crossMarginSummary"] as? [String: Any]
        else { return nil }

        let rawPositions = json["assetPositions"] as? [[String: Any]] ?? []
        self.init(
            address: address,
            marginSummary: MarginSummary(json: marginJSON),
            crossMarginSummary: MarginSummary(json: crossMarginJSON),
            crossMaintenanceMarginUsed: json.double("crossMaintenanceMarginUsed"),
            withdrawable: json.double("withdrawable"),
            positions: rawPositions.compactMap(PerpPosition.init(json:)),
            time: json.int64("time")
        )
    }
}

extension MarginSummary {
    nonisolated init(json: [String: Any]) {
        self.init(
            accountValue: json.double("accountValue"),
            totalNotionalPosition: json.double("totalNtlPos"),
            totalRawUsd: json.double("totalRawUsd"),
            totalMarginUsed: json.double("totalMarginUsed")
        )
    }
}

extension PerpPosition {
    nonisolated init?(json: [String: Any]) {
        guard let position = json["position"] as? [String: Any],
              let coin = position["coin"] as? String,
              let size = position.double("szi")
        else { return nil }

        self.init(
            coin: coin,
            size: size,
            entryPrice: position.double("entryPx"),
            positionValue: position.double("positionValue"),
            unrealizedPnl: position.double("unrealizedPnl"),
            returnOnEquity: position.double("returnOnEquity"),
            liquidationPrice: position.double("liquidationPx"),
            marginUsed: position.double("marginUsed"),
            leverage: (position["leverage"] as? [String: Any]).map(PositionLeverage.init(json:)),
            maxLeverage: position.int("maxLeverage")
        )
    }
}

extension PositionLeverage {
    nonisolated init(json: [String: Any]) {
        self.init(
            type: json["type"] as? String ?? "unknown",
            value: json.int("value")
        )
    }
}

extension OpenOrder {
    nonisolated init?(json: [String: Any]) {
        guard let coin = json["coin"] as? String,
              let rawSide = json["side"] as? String,
              let orderID = json.int64("oid")
        else { return nil }

        self.init(
            coin: coin,
            side: OrderSide(rawValue: rawSide) ?? .unknown,
            limitPrice: json.double("limitPx") ?? json.double("px"),
            size: json.double("sz"),
            originalSize: json.double("origSz"),
            reduceOnly: json["reduceOnly"] as? Bool ?? json["reduce_only"] as? Bool ?? false,
            orderID: orderID,
            timestamp: json.int64("timestamp") ?? json.int64("time")
        )
    }
}

extension UserFill {
    nonisolated init?(json: [String: Any]) {
        guard let coin = json["coin"] as? String,
              let rawSide = json["side"] as? String,
              let time = json.int64("time")
        else { return nil }

        self.init(
            coin: coin,
            price: json.double("px"),
            size: json.double("sz"),
            side: OrderSide(rawValue: rawSide) ?? .unknown,
            time: time,
            direction: json["dir"] as? String ?? "Fill",
            closedPnl: json.double("closedPnl"),
            orderID: json.int64("oid"),
            tradeID: json.int64("tid"),
            fee: json.double("fee"),
            feeToken: json["feeToken"] as? String,
            crossed: json.bool("crossed")
        )
    }
}
