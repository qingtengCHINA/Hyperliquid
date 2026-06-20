//
//  CoinDetailView.swift
//  Hyperliquid
//
//  Hyperliquid-mobile style market detail: compact chrome, symbol strip,
//  chart/order-book/trades tabs, TradingView-inspired chart surface, and
//  account tabs fed by live market streams.
//

import SwiftUI

struct CoinDetailView: View {
    @EnvironmentObject private var wallet: WalletManager
    @StateObject private var viewModel: CoinDetailViewModel
    @State private var selectedPanel: DetailPanelTab = .chart
    @State private var marketPickerPresented = false
    private let environment: HyperliquidEnvironment

    init(market: PerpMarket, environment: HyperliquidEnvironment = .mainnet) {
        self.environment = environment
        _viewModel = StateObject(
            wrappedValue: CoinDetailViewModel(
                market: market,
                info: InfoService(environment: environment),
                webSocket: HyperliquidWebSocket(environment: environment)
            )
        )
    }

    var body: some View {
        content
            .background(HLColor.background)
            .toolbar(.hidden, for: .navigationBar)
            .task { await viewModel.load() }
            .sheet(isPresented: $marketPickerPresented) {
                MarketPickerSheet(environment: environment) { market in
                    viewModel.selectMarket(market)
                    marketPickerPresented = false
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            ScrollView {
                VStack(spacing: 0) {
                    DetailTopChrome(environment: environment, walletState: wallet.state)
                    DetailMarketStripSkeleton()
                    DetailPrimaryTabs(selection: $selectedPanel)
                    DetailIntervalToolbar(
                        selectedInterval: viewModel.selectedInterval,
                        setInterval: viewModel.setInterval
                    )
                    loadingSurface
                }
            }
            .scrollIndicators(.hidden)

        case .loaded(let data):
            ScrollView {
                VStack(spacing: 0) {
                    DetailTopChrome(environment: environment, walletState: wallet.state)
                    DetailMarketStrip(data: data, openMarketPicker: { marketPickerPresented = true })
                    DetailPrimaryTabs(selection: $selectedPanel)
                    panelContent(data: data)
                }
            }
            .scrollIndicators(.hidden)

        case .failed(let message):
            VStack(spacing: 0) {
                DetailTopChrome(environment: environment, walletState: wallet.state)
                HLErrorState(message: message) {
                    Task { await viewModel.load() }
                }
            }
        }
    }

    private var loadingSurface: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 6)
                .fill(HLColor.surfaceElevated)
                .frame(height: 340)
                .padding(.horizontal, HLSpacing.md)
                .padding(.top, HLSpacing.md)
            ForEach(0..<4, id: \.self) { _ in
                HLSkeletonRow()
                    .padding(.horizontal, HLSpacing.md)
            }
        }
        .frame(minHeight: 520, alignment: .top)
    }

    @ViewBuilder
    private func panelContent(data: CoinDetailData) -> some View {
        switch selectedPanel {
        case .chart:
            VStack(spacing: 0) {
                DetailIntervalToolbar(
                    selectedInterval: viewModel.selectedInterval,
                    setInterval: viewModel.setInterval
                )
                TradingChartSurface(data: data, selectedInterval: viewModel.selectedInterval)
            }
        case .orderBook:
            DetailOrderBookSurface(orderBook: data.orderBook, midPrice: data.market.markPrice ?? data.market.midPrice)
        case .trades:
            DetailTradesSurface(trades: data.trades)
        }
    }
}

private enum DetailPanelTab: String, CaseIterable, Identifiable {
    case chart
    case orderBook
    case trades

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chart: return "图表"
        case .orderBook: return "订单簿"
        case .trades: return "最新成交"
        }
    }
}

private struct MarketPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: MarketsViewModel
    let onSelect: (PerpMarket) -> Void

    init(environment: HyperliquidEnvironment, onSelect: @escaping (PerpMarket) -> Void) {
        self.onSelect = onSelect
        _viewModel = StateObject(
            wrappedValue: MarketsViewModel(
                info: InfoService(environment: environment),
                webSocket: HyperliquidWebSocket(environment: environment)
            )
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: HLSpacing.sm) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(HLColor.textSecondary)
                    TextField("搜索交易对", text: $viewModel.searchText)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .foregroundStyle(HLColor.textPrimary)
                }
                .font(.system(size: 17, weight: .regular))
                .padding(.horizontal, HLSpacing.md)
                .frame(height: 46)
                .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }
                .padding(HLSpacing.md)

                content
            }
            .background(HLColor.background)
            .navigationTitle("选择交易对")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(HLColor.mint)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            VStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { _ in
                    HLSkeletonRow()
                        .padding(.horizontal, HLSpacing.md)
                        .padding(.vertical, HLSpacing.xs)
                }
            }
        case .loaded:
            if viewModel.filteredMarkets.isEmpty {
                HLEmptyState(systemImage: "magnifyingglass", title: "No markets", message: "No market matches this search.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(viewModel.filteredMarkets) { market in
                            MarketPickerRow(market: market)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    onSelect(market)
                                    dismiss()
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction {
                                    onSelect(market)
                                    dismiss()
                                }
                        }
                    }
                    .padding(.horizontal, HLSpacing.md)
                }
                .scrollIndicators(.hidden)
            }
        case .failed(let message):
            HLErrorState(message: message) {
                Task { await viewModel.load() }
            }
        }
    }
}

private struct MarketPickerRow: View {
    let market: PerpMarket

    var body: some View {
        HStack(spacing: HLSpacing.sm) {
            MarketIconView(coin: market.baseSymbol, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(market.pairName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text(marketSubtitle)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(priceText)
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(HLColor.textPrimary)
                Text(changeText)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.forChange(market.dayChangeFraction ?? 0))
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }

    private var priceText: String {
        guard let price = market.markPrice ?? market.midPrice else { return "--" }
        return price.formatted(.number.precision(.significantDigits(2...7)))
    }

    private var marketSubtitle: String {
        if market.isPerp {
            return "\(market.maxLeverage)x · perp #\(market.assetID)"
        }
        return "spot #\(market.assetID)"
    }

    private var changeText: String {
        guard let change = market.dayChangeFraction else { return "--" }
        return change.formatted(.percent.sign(strategy: .always()).precision(.fractionLength(2)))
    }
}

private struct DetailTopChrome: View {
    @Environment(\.appChromeActions) private var chromeActions
    let environment: HyperliquidEnvironment
    let walletState: WalletManager.State

    var body: some View {
        HStack(spacing: 12) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .accessibilityLabel("HyperExchange")

            Spacer()

            NetworkStatusMenu(environment: environment, walletState: walletState)

            DetailIconButton(systemImage: "gearshape", action: chromeActions.openSettings)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.vertical, 10)
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }
}

private struct DetailIconButton: View {
    let systemImage: String
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(HLColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }
}

private struct DetailMarketStrip: View {
    let data: CoinDetailData
    let openMarketPicker: () -> Void

    var body: some View {
        HStack(spacing: HLSpacing.sm) {
            MarketIconView(coin: data.market.baseSymbol, size: 38)

            Button(action: openMarketPicker) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: HLSpacing.sm) {
                        Text(data.market.pairName)
                            .font(.system(size: 24, weight: .regular))
                            .foregroundStyle(HLColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(HLColor.textSecondary)
                    }

                    Text(marketSubtitle)
                        .font(.system(size: 13, weight: .regular, design: .monospaced))
                        .foregroundStyle(HLColor.mint)
                }
                .frame(minWidth: 104, alignment: .leading)
            }
            .buttonStyle(.plain)

            Spacer(minLength: HLSpacing.sm)

            VStack(alignment: .trailing, spacing: 4) {
                Text(priceText)
                    .font(.system(size: 25, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .contentTransition(.numericText())

                Text(changeLine)
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.forChange(data.market.dayChangeFraction ?? 0))
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                    .contentTransition(.numericText())
            }
            .frame(width: 128, alignment: .trailing)

            DetailIconButton(systemImage: "chevron.down", action: openMarketPicker)
                .scaleEffect(0.84)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.vertical, 12)
        .background(HLColor.surface)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }

    private var priceText: String {
        guard let price = data.market.markPrice ?? data.market.midPrice else { return "--" }
        return price.formatted(.number.precision(.significantDigits(2...7)))
    }

    private var marketSubtitle: String {
        data.market.isPerp ? "\(data.market.maxLeverage)x" : data.market.kind.title
    }

    private var changeLine: String {
        guard let mark = data.market.markPrice ?? data.market.midPrice,
              let previous = data.market.prevDayPrice,
              let change = data.market.dayChangeFraction
        else { return "--" }

        let delta = mark - previous
        let signedDelta = delta.formatted(.number.sign(strategy: .always()).precision(.significantDigits(2...6)))
        let signedPercent = change.formatted(.percent.sign(strategy: .always()).precision(.fractionLength(2)))
        return "\(signedDelta) / \(signedPercent)"
    }
}

private struct DetailMarketStripSkeleton: View {
    var body: some View {
        HStack(spacing: HLSpacing.sm) {
            Circle()
                .fill(HLColor.surfaceElevated)
                .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 126, height: 22)
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 42, height: 13)
            }
            .frame(minWidth: 104, alignment: .leading)

            Spacer(minLength: HLSpacing.sm)

            VStack(alignment: .trailing, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 118, height: 24)
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 96, height: 13)
            }
            .frame(width: 128, alignment: .trailing)

            RoundedRectangle(cornerRadius: HLRadius.sm)
                .fill(HLColor.surfaceElevated)
                .frame(width: 37, height: 37)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.vertical, 12)
        .background(HLColor.surface)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }
}

private struct DetailPrimaryTabs: View {
    @Binding var selection: DetailPanelTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(DetailPanelTab.allCases) { tab in
                Button {
                    selection = tab
                } label: {
                    Text(tab.title)
                        .font(.system(size: 16, weight: selection == tab ? .semibold : .regular))
                        .foregroundStyle(selection == tab ? HLColor.textPrimary : HLColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .overlay(alignment: .bottom) {
                            if selection == tab {
                                Rectangle()
                                    .fill(HLColor.mint)
                                    .frame(height: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }
}

private struct DetailIntervalToolbar: View {
    let selectedInterval: CandleInterval
    let setInterval: (CandleInterval) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 20) {
                ForEach(CandleInterval.allCases) { interval in
                    Button {
                        setInterval(interval)
                    } label: {
                        Text(interval.label)
                            .font(.system(size: 16, weight: selectedInterval == interval ? .semibold : .regular))
                            .foregroundStyle(selectedInterval == interval ? HLColor.mint : HLColor.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, HLSpacing.md)
        }
        .scrollIndicators(.hidden)
        .frame(height: 48)
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator.opacity(0.6))
                .frame(height: 1)
        }
    }
}

private extension CandleInterval {
    var label: String {
        switch self {
        case .oneMinute: return "1分"
        case .fiveMinutes: return "5分"
        case .fifteenMinutes: return "15分"
        case .oneHour: return "1小时"
        case .oneDay: return "天"
        }
    }
}

private struct TradingChartSurface: View {
    let data: CoinDetailData
    let selectedInterval: CandleInterval

    private var visibleCandles: [Candle] {
        Array(data.candles.suffix(180))
    }

    var body: some View {
        VStack(spacing: 0) {
            chartHeader

            if visibleCandles.isEmpty {
                HLEmptyState(
                    systemImage: "chart.xyaxis.line",
                    title: "No candles",
                    message: "Waiting for live \(data.market.coin) candles."
                )
                .frame(height: 420)
            } else {
                LightweightCandleChartView(
                    candles: visibleCandles,
                    coin: data.market.coin,
                    interval: selectedInterval
                )
                .frame(height: 420)
            }
        }
        .background(HLColor.background)
    }

    private var chartHeader: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("\(data.market.pairName) · \(selectedInterval.label) · Hyperliquid")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(HLColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.68)

            Text(headerChangeText)
                .font(.system(size: 17, weight: .semibold, design: .monospaced))
                .foregroundStyle(headerChangeColor)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
        .padding(.top, 16)
        .padding(.horizontal, HLSpacing.md)
        .frame(height: 58, alignment: .topLeading)
    }

    private var headerChangeText: String {
        guard let last = visibleCandles.last else { return "--" }
        let delta = last.close - last.open
        let pct = last.open > 0 ? delta / last.open : 0
        let deltaText = delta.formatted(.number.sign(strategy: .always()).precision(.significantDigits(2...6)))
        let pctText = pct.formatted(.percent.sign(strategy: .always()).precision(.fractionLength(2)))
        return "\(last.close.formatted(.number.precision(.significantDigits(2...7))))  \(deltaText) (\(pctText))"
    }

    private var headerChangeColor: Color {
        guard let last = visibleCandles.last else { return HLColor.textSecondary }
        return last.close >= last.open ? HLColor.up : HLColor.down
    }
}

private struct DetailOrderBookSurface: View {
    let orderBook: OrderBook
    let midPrice: Double?

    private var asks: [BookLevel] {
        Array(orderBook.asks.prefix(13).reversed())
    }

    private var bids: [BookLevel] {
        Array(orderBook.bids.prefix(13))
    }

    private var maxSize: Double {
        max(asks.map(\.size).max() ?? 1, bids.map(\.size).max() ?? 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("价格")
                Spacer()
                Text("数量")
                Spacer()
                Text("订单")
            }
            .font(.system(size: 13, weight: .regular, design: .monospaced))
            .foregroundStyle(HLColor.textSecondary)
            .padding(.horizontal, HLSpacing.md)
            .frame(height: 36)

            VStack(spacing: 2) {
                ForEach(asks, id: \.self) { ask in
                    DetailBookRow(level: ask, maxSize: maxSize, color: HLColor.down)
                }

                Text(midText)
                    .font(.system(size: 24, weight: .medium, design: .monospaced))
                    .foregroundStyle(HLColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                    .padding(.horizontal, HLSpacing.md)

                ForEach(bids, id: \.self) { bid in
                    DetailBookRow(level: bid, maxSize: maxSize, color: HLColor.up)
                }
            }
            .padding(.bottom, HLSpacing.md)
        }
        .background(HLColor.background)
    }

    private var midText: String {
        guard let midPrice else { return "--" }
        return midPrice.formatted(.number.precision(.significantDigits(2...7)))
    }
}

private struct DetailBookRow: View {
    let level: BookLevel
    let maxSize: Double
    let color: Color

    var body: some View {
        ZStack(alignment: .trailing) {
            GeometryReader { proxy in
                Rectangle()
                    .fill(color.opacity(0.16))
                    .frame(width: max(3, proxy.size.width * CGFloat(level.size / max(maxSize, 1))))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            HStack(spacing: HLSpacing.sm) {
                Text(level.price.formatted(.number.precision(.significantDigits(2...7))))
                    .foregroundStyle(color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(level.size.formatted(.number.precision(.significantDigits(1...5))))
                    .foregroundStyle(HLColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text("\(level.orderCount)")
                    .foregroundStyle(HLColor.textSecondary)
                    .frame(width: 44, alignment: .trailing)
            }
            .font(.system(size: 13, weight: .regular, design: .monospaced))
            .padding(.horizontal, HLSpacing.md)
        }
        .frame(height: 29)
    }
}

private struct DetailTradesSurface: View {
    let trades: [RecentTrade]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("方向")
                    .frame(width: 54, alignment: .leading)
                Text("价格")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("数量")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text("时间")
                    .frame(width: 72, alignment: .trailing)
            }
            .font(.system(size: 13, weight: .regular, design: .monospaced))
            .foregroundStyle(HLColor.textSecondary)
            .padding(.horizontal, HLSpacing.md)
            .frame(height: 38)

            if trades.isEmpty {
                HLEmptyState(
                    systemImage: "clock.arrow.circlepath",
                    title: "Waiting",
                    message: "Recent trades stream live after the market feed connects."
                )
                .frame(height: 420)
            } else {
                VStack(spacing: 0) {
                    ForEach(trades.prefix(40)) { trade in
                        HStack(spacing: HLSpacing.sm) {
                            Text(trade.side.title)
                                .foregroundStyle(trade.side == .buy ? HLColor.up : HLColor.down)
                                .frame(width: 54, alignment: .leading)
                            Text(trade.price.formatted(.number.precision(.significantDigits(2...7))))
                                .foregroundStyle(HLColor.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(trade.size.formatted(.number.precision(.significantDigits(1...5))))
                                .foregroundStyle(HLColor.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            Text(trade.date.formatted(.dateTime.hour().minute().second()))
                                .foregroundStyle(HLColor.textTertiary)
                                .frame(width: 72, alignment: .trailing)
                        }
                        .font(.system(size: 13, weight: .regular, design: .monospaced))
                        .padding(.horizontal, HLSpacing.md)
                        .frame(height: 30)
                    }
                }
                .padding(.bottom, HLSpacing.md)
            }
        }
        .background(HLColor.background)
    }
}
