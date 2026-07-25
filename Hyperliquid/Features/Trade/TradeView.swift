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
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @EnvironmentObject private var learnProgress: LearnProgressStore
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
                .dismissableKeyboardToolbar()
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
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .fill(HLColor.surfaceElevated)
                        .frame(height: 200)
                        .padding(.horizontal, HLSpacing.md)
                        .padding(.vertical, HLSpacing.sm)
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
                    learnHintBar
                    coachMarkBar
                    marketStrip
                    tradeChartSection
                    HStack(spacing: 0) {
                        ticketPane.frame(width: max(214, proxy.size.width * 0.63), alignment: .top)
                        Rectangle().fill(HLColor.separator).frame(width: 1)
                        DepthLadderPane(
                            orderBook: viewModel.orderBook,
                            midPrice: viewModel.selectedMarket?.markPrice ?? viewModel.selectedMarket?.midPrice,
                            status: viewModel.bookStatus
                        )
                        .frame(maxWidth: .infinity, alignment: .top)
                        .onAppear { taskStore.recordProgress(metric: "viewOrderBook", value: 1) }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(HLColor.background)
        .onTapGesture { hideKeyboard() }
    }

    private var tradeChartSection: some View {
        VStack(spacing: 0) {
            HStack(spacing: HLSpacing.sm) {
                Text("K线")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(HLColor.textSecondary)
                Spacer()
                ForEach(CandleInterval.allCases) { interval in
                    Button {
                        viewModel.setInterval(interval)
                    } label: {
                        Text(interval.title)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(viewModel.selectedInterval == interval ? HLColor.background : HLColor.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                viewModel.selectedInterval == interval ? HLColor.mint : HLColor.surfaceElevated,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
                HStack(spacing: 4) {
                    Circle()
                        .fill(viewModel.candleStatus == .live ? HLColor.mint : HLColor.warning)
                        .frame(width: 6, height: 6)
                    Text(viewModel.candleStatus.title)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(HLColor.textTertiary)
                }
            }
            .padding(.horizontal, HLSpacing.md)
            .padding(.vertical, 8)

            if viewModel.candles.isEmpty {
                RoundedRectangle(cornerRadius: HLRadius.sm)
                    .fill(HLColor.surfaceElevated)
                    .frame(height: 180)
                    .overlay {
                        Text(viewModel.candleStatus == .connecting ? "加载 K 线…" : "暂无 K 线数据")
                            .font(.system(size: 13))
                            .foregroundStyle(HLColor.textTertiary)
                    }
                    .padding(.horizontal, HLSpacing.md)
                    .padding(.bottom, HLSpacing.sm)
            } else {
                LightweightCandleChartView(
                    candles: viewModel.candles,
                    coin: viewModel.selectedMarket?.coin ?? "",
                    interval: viewModel.selectedInterval
                )
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: HLRadius.sm))
                .padding(.horizontal, HLSpacing.md)
                .padding(.bottom, HLSpacing.sm)
            }
        }
        .background(HLColor.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HLColor.separator).frame(height: 1)
        }
    }


    private var learnHintBar: some View {
        NavigationLink {
            if let lesson = LearnCurriculum.lesson(id: "perps-long-short") {
                LearnLessonDetailView(lesson: lesson)
            } else {
                Text("课程加载失败").foregroundStyle(HLColor.textSecondary)
            }
        } label: {
            HStack(spacing: HLSpacing.sm) {
                Image(systemName: "graduationcap.fill")
                    .foregroundStyle(HLColor.mint)
                Text("不懂做多/做空？点这里 3 分钟学会")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(HLColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HLColor.textTertiary)
            }
            .padding(.horizontal, HLSpacing.md)
            .padding(.vertical, 10)
            .background(HLColor.surfaceElevated)
        }
        .buttonStyle(.plain)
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
                if let funding = viewModel.selectedMarket?.funding, funding != 0 {
                    Text("F: \(fundingRatePct(funding))")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(funding > 0 ? HLColor.down : HLColor.up)
                        .onAppear { taskStore.recordProgress(metric: "viewFundingRate", value: 1) }
                }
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

            // Leverage + margin mode (open/close tickets only)
            if !viewModel.orderKind.isTrigger {
                leverageAndMarginControls
                    .padding(.bottom, 10)
            }

            // Price / trigger input
            if viewModel.orderKind == .limit {
                inputRow(title: "价格 (USDC)", text: $viewModel.priceText, trailing: "Mid")
            } else if viewModel.orderKind.isTrigger {
                inputRow(title: "触发价", text: $viewModel.triggerPriceText, trailing: "USDC")
                    .padding(.bottom, HLSpacing.sm)
            } else {
                inputRow(title: "滑点", text: $viewModel.slippageText, trailing: "%")
            }

            // Size + reduce-only only apply to open/close tickets, not position SL/TP.
            if !viewModel.orderKind.isTrigger {
                inputRow(title: "金额", text: $viewModel.sizeText, trailing: "USDC")
                    .padding(.bottom, HLSpacing.sm)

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
            }

            // Order metrics
            VStack(spacing: HLSpacing.xs) {
                HLMetricRow(title: "可用余额", value: engine.portfolio.availableBalance.formatted(.currency(code: "USD").precision(.fractionLength(2))))
                if viewModel.orderKind.isTrigger {
                    HLMetricRow(title: "触发价", value: formatNum(viewModel.parsedTriggerPrice) ?? "--")
                    if let coin = viewModel.selectedMarket?.coin,
                       let pos = engine.position(for: coin) {
                        HLMetricRow(title: "当前持仓", value: "\(pos.direction) \(abs(pos.size).formatted(.number.precision(.significantDigits(2...6))))")
                    } else {
                        HLMetricRow(title: "当前持仓", value: "无", valueColor: HLColor.warning)
                    }
                } else {
                    HLMetricRow(title: "预估价格", value: formatNum(viewModel.effectivePrice) ?? "--")
                    HLMetricRow(title: "订单价值", value: formatNum(viewModel.notional).map { "$\($0)" } ?? "--", valueColor: HLColor.textPrimary)
                    HLMetricRow(title: "基础数量", value: formatBaseSize(viewModel.baseSize))
                    HLMetricRow(title: "预估保证金", value: formatNum(viewModel.estimatedMargin).map { "$\($0)" } ?? "--")
                    HLMetricRow(title: "杠杆 / 模式", value: "\(String(format: "%.0f", viewModel.leverage))x · \(viewModel.marginMode.title)")
                }
            }
            .padding(.vertical, HLSpacing.sm)
            .overlay(alignment: .top) {
                Rectangle().fill(HLColor.separator).frame(height: 1)
            }

            // Submit button
            let disabled = viewModel.blockingReason() != nil || viewModel.isSubmitting
            Button {
                let kind = viewModel.orderKind
                let lev = viewModel.leverage
                let mode = viewModel.marginMode
                viewModel.submitVirtual(engine: engine)
                if let msg = viewModel.submissionMessage,
                   msg.hasPrefix("Virtual") || msg.hasPrefix("Limit") {
                    // Track leverage / margin-mode task progress after a successful open/close.
                    // Engine-backed leverageMin also reads position/trade history.
                    if lev >= 5 {
                        let prev = taskStore.progress.taskProgress["leverageMin"] ?? 0
                        taskStore.recordProgress(metric: "leverageMin", value: max(prev, lev))
                    }
                    let key = mode == .cross ? "usedMarginModeCross" : "usedMarginModeIsolated"
                    taskStore.recordProgress(metric: key, value: 1)
                    let usedCross = (taskStore.progress.taskProgress["usedMarginModeCross"] ?? 0) >= 1
                        || mode == .cross
                    let usedIsolated = (taskStore.progress.taskProgress["usedMarginModeIsolated"] ?? 0) >= 1
                        || mode == .isolated
                    if usedCross && usedIsolated {
                        taskStore.recordProgress(metric: "bothMarginModesUsed", value: 1)
                    }
                }
                if let msg = viewModel.submissionMessage, msg.contains("已设置") {
                    if kind == .stopLoss {
                        taskStore.recordProgress(metric: "stopLossSetCount", value: 1)
                    } else if kind == .takeProfit {
                        taskStore.recordProgress(metric: "takeProfitSetCount", value: 1)
                    }
                    // If both SL and TP are set on the position, compute R/R
                    if let coin = viewModel.selectedMarket?.coin,
                       let pos = engine.position(for: coin),
                       let sl = pos.stopLossPrice, sl > 0,
                       let tp = pos.takeProfitPrice, tp > 0,
                       let entry = pos.entryPrice, entry > 0 {
                        let risk = abs(entry - sl)
                        let reward = abs(tp - entry)
                        if risk > 0 {
                            taskStore.recordProgress(metric: "riskRewardRatioMin", value: reward / risk)
                        }
                    }
                }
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

    private var leverageAndMarginControls: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            HStack {
                Text("杠杆")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(HLColor.textSecondary)
                Spacer()
                Text("\(String(format: "%.0f", viewModel.leverage))x")
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(leverageColor(viewModel.leverage))
                    .contentTransition(.numericText())
            }
            Slider(
                value: $viewModel.leverage,
                in: 1...viewModel.maxLeverageForSelectedMarket,
                step: 1
            )
            .tint(HLColor.mint)
            .onChange(of: viewModel.leverage) { _, _ in
                viewModel.clampLeverageToMarket()
            }

            HStack(spacing: HLSpacing.xs) {
                ForEach([1.0, 5.0, 10.0, 20.0, 50.0], id: \.self) { preset in
                    let maxLev = viewModel.maxLeverageForSelectedMarket
                    if preset <= maxLev {
                        Button {
                            viewModel.leverage = preset
                        } label: {
                            Text("\(Int(preset))x")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(viewModel.leverage == preset ? HLColor.background : HLColor.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    viewModel.leverage == preset ? HLColor.mint : HLColor.surfaceElevated,
                                    in: RoundedRectangle(cornerRadius: HLRadius.sm)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 0) {
                marginModeButton(.cross)
                marginModeButton(.isolated)
            }
            .frame(height: 36)
            .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.separator, lineWidth: 1)
        }
    }

    private func marginModeButton(_ mode: MarginMode) -> some View {
        Button {
            viewModel.marginMode = mode
        } label: {
            Text(mode.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(viewModel.marginMode == mode ? HLColor.background : HLColor.textPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(viewModel.marginMode == mode ? HLColor.mint : Color.clear, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        }
        .buttonStyle(.plain)
    }

    private func leverageColor(_ leverage: Double) -> Color {
        if leverage <= 5 { return HLColor.mint }
        if leverage <= 20 { return HLColor.warning }
        return HLColor.down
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

// metricRow replaced by HLMetricRow

    private var submitTitle: String {
        switch viewModel.orderKind {
        case .stopLoss: return "设置止损"
        case .takeProfit: return "设置止盈"
        case .limit, .market:
            return viewModel.side == .buy ? "虚拟买入" : "虚拟卖出"
        }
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

    private func formatBaseSize(_ value: Double?) -> String {
        guard let value, value > 0 else { return "--" }
        let symbol = viewModel.selectedMarket?.baseSymbol ?? ""
        return "\(value.formatted(.number.precision(.significantDigits(2...6)))) \(symbol)"
    }

    private func fundingRatePct(_ rate: Double) -> String {
        let pct = rate * 100
        return String(format: "%.4f%%", pct)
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

            HLChromeButton(systemImage: "gearshape", action: chromeActions.openSettings)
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
    private let heights: [CGFloat] = [36, 44, 44, 44, 42, 34, 46]
    var body: some View {
        VStack(spacing: HLSpacing.sm) {
            ForEach(heights.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: HLRadius.sm).fill(HLColor.surfaceElevated).frame(height: heights[index])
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


private extension TradeView {
    var coachMarkBar: some View {
        HStack(spacing: HLSpacing.sm) {
            coachChip(title: "做多", lessonID: "perps-long-short")
            coachChip(title: "保证金", lessonID: "risk-margin")
            coachChip(title: "杠杆", lessonID: "risk-leverage")
            coachChip(title: "强平", lessonID: "risk-liquidation")
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.bottom, 8)
        .background(HLColor.background)
    }

    func coachChip(title: String, lessonID: String) -> some View {
        let isCompleted = learnProgress.isCompleted(lessonID)
        return NavigationLink {
            if let lesson = LearnCurriculum.lesson(id: lessonID) {
                LearnLessonDetailView(lesson: lesson)
            } else {
                Text("课程加载失败").foregroundStyle(HLColor.textSecondary)
            }
        } label: {
            HStack(spacing: 4) {
                if isCompleted {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(HLColor.mint)
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(HLColor.surfaceElevated, in: Capsule())
            .overlay {
                Capsule().stroke(isCompleted ? HLColor.mint.opacity(0.45) : HLColor.separator, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) 概念\(isCompleted ? "（已学完）" : "")")
    }
}
