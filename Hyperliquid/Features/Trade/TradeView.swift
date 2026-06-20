//
//  TradeView.swift
//  HyperExchange
//
//  Virtual trading screen for learning. Live market data from Hyperliquid,
//  simulated order placement with no real money at risk.
//

import SwiftUI

struct TradeView: View {
    @EnvironmentObject private var engine: VirtualTradingEngine
    @StateObject private var viewModel: TradeViewModel
    private let environment: HyperliquidEnvironment

    init(environment: HyperliquidEnvironment = .mainnet) {
        self.environment = environment
        _viewModel = StateObject(
            wrappedValue: TradeViewModel(
                info: InfoService(environment: environment),
                webSocket: HyperliquidWebSocket(environment: environment)
            )
        )
    }

    var body: some View {
        NavigationStack {
            content
                .background(HLColor.background)
                .toolbar(.hidden, for: .navigationBar)
        }
        .task { await viewModel.load() }
        .onChange(of: viewModel.selectedCoin) { _, _ in
            viewModel.selectedMarketDidChange()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            tradeLoadingSurface

        case .failed(let message):
            VStack(spacing: 0) {
                TradeTopChrome(environment: environment)
                HLErrorState(message: message) {
                    Task { await viewModel.load() }
                }
            }
            .background(HLColor.background)

        case .loaded:
            if viewModel.sortedMarkets.isEmpty {
                VStack(spacing: 0) {
                    TradeTopChrome(environment: environment)
                    HLEmptyState(systemImage: "arrow.left.arrow.right",
                                 title: "No markets",
                                 message: "Perp metadata was empty.")
                }
                .background(HLColor.background)
            } else {
                tradeSurface
            }
        }
    }

    private var tradeLoadingSurface: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    TradeTopChrome(environment: environment)
                    TradeMarketStripSkeleton()
                    HStack(alignment: .top, spacing: 0) {
                        TradeTicketSkeleton()
                            .frame(width: max(214, proxy.size.width * 0.63), alignment: .top)
                        Rectangle().fill(HLColor.separator).frame(width: 1)
                        DepthLadderSkeleton()
                            .frame(maxWidth: .infinity, alignment: .top)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(HLColor.background)
    }

    private var tradeSurface: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    TradeTopChrome(environment: environment)
                    marketStrip
                    HStack(spacing: 0) {
                        ticketPane.frame(width: max(214, proxy.size.width * 0.63), alignment: .top)
                        Rectangle().fill(HLColor.separator).frame(width: 1)
                        DepthLadderPane(
                            orderBook: viewModel.orderBook,
                            midPrice: viewModel.selectedMarket?.markPrice ?? viewModel.selectedMarket?.midPrice,
                            status: viewModel.bookStatus
                        )
                        .frame(maxWidth: .infinity, alignment: .top)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(HLColor.background)
    }

    private var marketStrip: some View {
        HStack(spacing: HLSpacing.sm) {
            MarketIconView(coin: viewModel.selectedMarket?.baseSymbol ?? "BTC", size: 34)

            VStack(alignment: .leading, spacing: 2) {
                Menu {
                    Picker("Market", selection: $viewModel.selectedCoin) {
                        ForEach(viewModel.sortedMarkets) { market in
                            Text(market.pairName).tag(market.coin)
                        }
                    }
                } label: {
                    HStack(spacing: HLSpacing.xs) {
                        Text(viewModel.selectedMarket?.pairName ?? "BTC-USDC")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(HLColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(HLColor.textSecondary)
                    }
                }
                .buttonStyle(.plain)

                Text("\(viewModel.selectedMarket?.maxLeverage ?? 0)x")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(HLColor.mint)
            }
            .frame(width: 104, alignment: .leading)

            Spacer(minLength: HLSpacing.sm)

            VStack(alignment: .trailing, spacing: 2) {
                Text(formatPrice(viewModel.selectedMarket?.markPrice))
                    .font(.system(size: 28, weight: .medium, design: .monospaced))
                    .foregroundStyle(HLColor.textPrimary)
                    .contentTransition(.numericText())
                Text(changeLine)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.forChange(viewModel.selectedMarket?.dayChangeFraction ?? 0))
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }
            .frame(width: 118, alignment: .trailing)

            // Virtual balance badge
            VStack(alignment: .trailing, spacing: 2) {
                Text("虚拟余额")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(HLColor.textTertiary)
                Text(engine.portfolio.currentBalance.formatted(.currency(code: "USD").precision(.fractionLength(0))))
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .foregroundStyle(HLColor.mint)
            }
            .padding(.leading, HLSpacing.sm)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.vertical, 12)
        .background(HLColor.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HLColor.separator).frame(height: 1)
        }
    }

    private var ticketPane: some View {
        VStack(spacing: 0) {
            // Order type selector
            HStack(spacing: HLSpacing.sm) {
                Menu {
                    Picker("Order Type", selection: $viewModel.orderKind) {
                        ForEach(OrderTicketKind.allCases) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                } label: {
                    HStack(spacing: HLSpacing.xs) {
                        Text(viewModel.orderKind.title)
                            .font(.system(size: 14, weight: .regular, design: .monospaced))
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(HLColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, HLSpacing.sm)

            // Side selector
            HStack(spacing: 0) {
                sideButton(title: "买入 / 做多", isSelected: viewModel.side == .buy, color: HLColor.mint) {
                    viewModel.side = .buy
                }
                sideButton(title: "卖出 / 做空", isSelected: viewModel.side == .sell, color: HLColor.down) {
                    viewModel.side = .sell
                }
            }
            .frame(height: 44)
            .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
            .padding(.bottom, 10)

            // Price input
            if viewModel.orderKind == .limit {
                inputRow(title: "价格 (USDC)", text: $viewModel.priceText, trailing: "Mid")
            } else if viewModel.orderKind.isTrigger {
                inputRow(title: "触发价", text: $viewModel.triggerPriceText, trailing: "USDC")
                inputRow(title: "滑点", text: $viewModel.slippageText, trailing: "%")
            } else {
                inputRow(title: "滑点", text: $viewModel.slippageText, trailing: "%")
            }

            // Size input
            inputRow(title: "数量", text: $viewModel.sizeText, trailing: "USDC")
                .padding(.bottom, HLSpacing.sm)

            // Reduce only toggle
            Button {
                viewModel.reduceOnly.toggle()
            } label: {
                HStack(spacing: HLSpacing.sm) {
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(viewModel.reduceOnly ? HLColor.mint : HLColor.separator, lineWidth: 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(viewModel.reduceOnly ? HLColor.mint.opacity(0.18) : Color.clear)
                        )
                        .overlay {
                            if viewModel.reduceOnly {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(HLColor.mint)
                            }
                        }
                        .frame(width: 24, height: 24)
                    Text("只减仓")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(HLColor.textPrimary)
                    Spacer()
                }
            }
            .buttonStyle(.plain)
            .frame(height: 26)
            .padding(.bottom, HLSpacing.sm)

            // Order metrics
            VStack(spacing: HLSpacing.xs) {
                metricRow(title: "虚拟余额", value: engine.portfolio.currentBalance.formatted(.currency(code: "USD").precision(.fractionLength(2))))
                metricRow(title: "预估价格", value: formatNum(viewModel.effectivePrice) ?? "--")
                metricRow(title: "订单价值", value: formatNum(viewModel.notional).map { "$\($0)" } ?? "--")
            }
            .padding(.vertical, HLSpacing.sm)
            .overlay(alignment: .top) {
                Rectangle().fill(HLColor.separator).frame(height: 1)
            }

            // Submit button
            let disabled = viewModel.blockingReason() != nil || viewModel.isSubmitting
            Button {
                viewModel.submitVirtual(engine: engine)
            } label: {
                HStack {
                    if viewModel.isSubmitting {
                        ProgressView().tint(HLColor.background)
                    }
                    Text(submitTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(HLColor.background)
                }
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(submitColor.opacity(disabled ? 0.38 : 1), in: RoundedRectangle(cornerRadius: HLRadius.sm))
            }
            .buttonStyle(.plain)
            .disabled(disabled)
            .padding(.top, HLSpacing.sm)

            // Message
            if let msg = viewModel.submissionMessage {
                Text(msg)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(HLColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, HLSpacing.sm)
            } else if let reason = viewModel.blockingReason() {
                Text(reason)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(HLColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, HLSpacing.sm)
            }
        }
        .padding(.horizontal, HLSpacing.sm)
        .padding(.vertical, 10)
    }

    private func sideButton(title: String, isSelected: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSelected ? HLColor.background : HLColor.textPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isSelected ? color : Color.clear, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func inputRow(title: String, text: Binding<String>, trailing: String) -> some View {
        HStack(spacing: HLSpacing.xs) {
            Text(title)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Spacer(minLength: HLSpacing.xs)
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 16, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .frame(minWidth: 58)
            Text(trailing)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(trailing == "Mid" ? HLColor.mint : HLColor.textSecondary)
        }
        .frame(height: 44)
        .padding(.horizontal, HLSpacing.sm)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.separator, lineWidth: 1)
        }
    }

    private func metricRow(title: String, value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 14, weight: .regular)).foregroundStyle(HLColor.textSecondary)
            Spacer()
            Text(value).font(.system(size: 14, weight: .regular, design: .monospaced)).foregroundStyle(HLColor.textPrimary)
        }
    }

    private var submitTitle: String {
        viewModel.side == .buy ? "虚拟买入" : "虚拟卖出"
    }

    private var submitColor: Color {
        viewModel.side == .buy ? HLColor.mint : HLColor.down
    }

    private var changeLine: String {
        guard let market = viewModel.selectedMarket,
              let mark = market.markPrice,
              let previous = market.prevDayPrice,
              let change = market.dayChangeFraction
        else { return "--" }
        let delta = mark - previous
        let signedDelta = delta.formatted(.number.sign(strategy: .always()).precision(.significantDigits(2...6)))
        let signedPercent = change.formatted(.percent.sign(strategy: .always()).precision(.fractionLength(2)))
        return "\(signedDelta) / \(signedPercent)"
    }

    private func formatPrice(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.number.precision(.significantDigits(2...7)))
    }

    private func formatNum(_ value: Double?) -> String? {
        guard let value else { return nil }
        return value.formatted(.number.precision(.significantDigits(2...8)))
    }
}

// MARK: - Shared sub-views

private struct TradeTopChrome: View {
    @Environment(\.appChromeActions) private var chromeActions
    let environment: HyperliquidEnvironment

    var body: some View {
        HStack(spacing: 12) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .accessibilityLabel("HyperExchange")

            Spacer()

            NetworkStatusMenu(environment: environment, walletState: .locked)

            IconButton(systemImage: "gearshape", action: chromeActions.openSettings)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HLColor.separator).frame(height: 1)
        }
    }
}

private struct IconButton: View {
    let systemImage: String
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(HLColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.separator, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }
}

private struct TradeMarketStripSkeleton: View {
    var body: some View {
        HStack(spacing: HLSpacing.sm) {
            Circle().fill(HLColor.surfaceElevated).frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4).fill(HLColor.surfaceElevated).frame(width: 104, height: 18)
                RoundedRectangle(cornerRadius: 4).fill(HLColor.surfaceElevated).frame(width: 34, height: 13)
            }.frame(width: 104, alignment: .leading)
            Spacer(minLength: HLSpacing.sm)
            VStack(alignment: .trailing, spacing: 8) {
                RoundedRectangle(cornerRadius: 4).fill(HLColor.surfaceElevated).frame(width: 112, height: 26)
                RoundedRectangle(cornerRadius: 4).fill(HLColor.surfaceElevated).frame(width: 96, height: 14)
            }.frame(width: 118, alignment: .trailing)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.vertical, 12)
        .background(HLColor.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HLColor.separator).frame(height: 1)
        }
    }
}

private struct TradeTicketSkeleton: View {
    var body: some View {
        VStack(spacing: HLSpacing.sm) {
            ForEach([36, 44, 44, 44, 42, 34, 46], id: \.self) { h in
                RoundedRectangle(cornerRadius: HLRadius.sm).fill(HLColor.surfaceElevated).frame(height: CGFloat(h))
            }
        }
        .padding(.horizontal, HLSpacing.sm)
        .padding(.vertical, 10)
    }
}

private struct DepthLadderSkeleton: View {
    var body: some View {
        VStack(spacing: 8) {
            ForEach(0..<18, id: \.self) { _ in
                HStack(spacing: HLSpacing.xs) {
                    RoundedRectangle(cornerRadius: 3).frame(width: 48, height: 12)
                    Spacer()
                    RoundedRectangle(cornerRadius: 3).frame(width: 42, height: 12)
                }
                .foregroundStyle(HLColor.surfaceElevated)
                .padding(.horizontal, HLSpacing.sm)
            }
        }
        .padding(.vertical, 12)
    }
}

private struct DepthLadderPane: View {
    let orderBook: OrderBook?
    let midPrice: Double?
    let status: LiveMarketStatus

    private var asks: [BookLevel] {
        Array((orderBook?.asks.prefix(6) ?? []).reversed())
    }
    private var bids: [BookLevel] {
        Array(orderBook?.bids.prefix(6) ?? [])
    }
    private var maxSize: Double {
        max(asks.map(\.size).max() ?? 1, bids.map(\.size).max() ?? 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("价格").frame(maxWidth: .infinity, alignment: .leading)
                Text("数量").frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 13, weight: .regular, design: .monospaced))
            .foregroundStyle(HLColor.textSecondary)
            .padding(.bottom, HLSpacing.xs)

            HStack(spacing: HLSpacing.xs) {
                Circle().fill(status == .live ? HLColor.mint : HLColor.warning).frame(width: 6, height: 6)
                Text(status.title).font(.system(size: 12, weight: .regular, design: .monospaced)).foregroundStyle(HLColor.textTertiary)
                Spacer()
            }
            .padding(.bottom, HLSpacing.xs)

            VStack(spacing: 2) {
                ForEach(asks, id: \.self) { ask in
                    depthRow(level: ask, color: HLColor.down)
                }

                Text(midText)
                    .font(.system(size: 22, weight: .medium, design: .monospaced))
                    .foregroundStyle(HLColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                    .contentTransition(.numericText())

                ForEach(bids, id: \.self) { bid in
                    depthRow(level: bid, color: HLColor.up)
                }
            }
        }
        .padding(.horizontal, HLSpacing.sm)
        .padding(.top, 10)
    }

    private func depthRow(level: BookLevel, color: Color) -> some View {
        ZStack(alignment: .trailing) {
            GeometryReader { proxy in
                Rectangle()
                    .fill(color.opacity(0.18))
                    .frame(width: max(3, proxy.size.width * CGFloat(level.size / max(maxSize, 1))))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            HStack(spacing: HLSpacing.xs) {
                Text(level.price.formatted(.number.precision(.significantDigits(2...7))))
                    .foregroundStyle(color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(level.size.formatted(.number.precision(.significantDigits(1...4))))
                    .foregroundStyle(HLColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 13, weight: .regular, design: .monospaced))
            .padding(.horizontal, HLSpacing.xs)
        }
        .frame(height: 32)
    }

    private var midText: String {
        guard let midPrice else { return "$--" }
        return "$\(midPrice.formatted(.number.precision(.significantDigits(2...7))))"
    }
}

#Preview {
    TradeView(environment: .testnet)
        .environmentObject(VirtualTradingEngine())
        .preferredColorScheme(.dark)
}
