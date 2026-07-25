//
//  PortfolioView.swift
//  HyperExchange
//
//  Virtual portfolio with P&L tracking, trade history, and learning stats.
//

import SwiftUI

struct PortfolioView: View {
    @EnvironmentObject private var engine: VirtualTradingEngine
    @EnvironmentObject private var analyticsStore: AnalyticsStore
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @EnvironmentObject private var badgeStore: BadgeStore
    @EnvironmentObject private var progressStore: LearnProgressStore
    @State private var selectedTab: PortfolioTab = .overview
    @State private var showResetAlert = false
    @State private var liveMids: [String: Double] = [:]
    @State private var fundingRates: [String: Double] = [:]
    @State private var closeMessage: String?
    private let environment: HyperliquidEnvironment

    init(environment: HyperliquidEnvironment = .mainnet) {
        self.environment = environment
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                chrome
                tabBar
                tabContent
            }
            .background(HLColor.background)
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            await refreshLiveMids()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                await refreshLiveMids()
            }
        }
    }

    private func refreshLiveMids() async {
        let info = InfoService(environment: environment)
        do {
            liveMids = try await info.fetchAllMids()
        } catch {
            return
        }
        // Evaluate stop-loss / take-profit triggers first, then liquidations.
        // This wires the engine's SL/TP monitoring that was previously unused.
        engine.checkStopLossTakeProfit(currentPrices: liveMids)
        engine.checkLiquidations(currentPrices: liveMids)

        // Apply funding periodically (throttled internally to 60s for education).
        // Real Hyperliquid settles every 8h; this makes the concept observable.
        if fundingRates.isEmpty {
            fundingRates = await Self.fetchFundingRates(info: info, coins: Set(engine.positions.map(\.coin)))
        }
        if !fundingRates.isEmpty {
            engine.applyFundingIfDue(rates: fundingRates)
        }

        analyticsStore.syncWithEngine(engine)
        // Re-check tasks + badges against fresh engine state
        taskStore.checkAllTasks()
        badgeStore.checkAllUnlocks(
            lessonProgress: progressStore.progress,
            taskProgress: taskStore.progress,
            engine: engine
        )
    }

    private static func fetchFundingRates(info: any HyperliquidInfoProviding, coins: Set<String>) async -> [String: Double] {
        guard !coins.isEmpty else { return [:] }
        guard let markets = try? await info.fetchPerpMarkets() else { return [:] }
        var rates: [String: Double] = [:]
        for m in markets where coins.contains(m.coin) {
            if let f = m.funding { rates[m.coin] = f }
        }
        return rates
    }

    private var chrome: some View {
        HStack(spacing: 12) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .accessibilityLabel("HyperExchange")

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("虚拟余额")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(HLColor.textTertiary)
                Text(engine.portfolio.currentBalance.formatted(.currency(code: "USD").precision(.fractionLength(2))))
                    .font(.system(size: 20, weight: .semibold, design: .monospaced))
                    .foregroundStyle(HLColor.mint)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HLColor.separator).frame(height: 1)
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(PortfolioTab.allCases) { tab in
                Button { selectedTab = tab } label: {
                    Text(tab.title)
                        .font(.system(size: 16, weight: selectedTab == tab ? .semibold : .regular))
                        .foregroundStyle(selectedTab == tab ? HLColor.textPrimary : HLColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .overlay(alignment: .bottom) {
                            if selectedTab == tab {
                                Rectangle().fill(HLColor.mint).frame(height: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HLColor.separator).frame(height: 1)
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .overview:
            overviewTab
        case .positions:
            positionsTab
        case .history:
            historyTab
        case .journal:
            TradeJournalView()
        case .analytics:
            AnalyticsView()
        }
    }

    // MARK: - Overview

    private var overviewTab: some View {
        ScrollView {
            VStack(spacing: HLSpacing.md) {
                // Stats card
                VStack(spacing: 22) {
                    HLStatLine(title: "初始余额", value: engine.portfolio.startingBalance.formatted(.currency(code: "USD").precision(.fractionLength(0))))
                    HLStatLine(title: "当前余额", value: engine.portfolio.currentBalance.formatted(.currency(code: "USD").precision(.fractionLength(2))))
                    HLStatLine(title: "总权益", value: engine.portfolio.totalEquity.formatted(.currency(code: "USD").precision(.fractionLength(2))), valueColor: HLColor.mint)
                    HLStatLine(title: "可用保证金", value: engine.portfolio.availableBalance.formatted(.currency(code: "USD").precision(.fractionLength(2))))
                    HLStatLine(title: "已用保证金", value: engine.portfolio.usedMargin.formatted(.currency(code: "USD").precision(.fractionLength(2))))
                    HLStatLine(title: "未实现盈亏", value: pnlText(engine.totalUnrealizedPnL(currentPrices: liveMids)), valueColor: HLColor.forChange(engine.totalUnrealizedPnL(currentPrices: liveMids)))
                    HLStatLine(title: "总盈亏", value: pnlText(engine.portfolio.totalPnL), valueColor: HLColor.forChange(engine.portfolio.totalPnL))
                    HLStatLine(title: "收益率", value: returnText, valueColor: HLColor.forChange(engine.portfolio.returnPercent))
                    HLStatLine(title: "总交易次数", value: "\(engine.portfolio.totalTrades)")
                    HLStatLine(title: "胜率", value: winRateText)
                    if engine.portfolio.totalFundingPaid > 0 || engine.portfolio.totalFundingReceived > 0 {
                        HLStatLine(title: "累计资金费", value: pnlText(engine.portfolio.totalFundingReceived - engine.portfolio.totalFundingPaid), valueColor: HLColor.forChange(engine.portfolio.totalFundingReceived - engine.portfolio.totalFundingPaid))
                    }
                }
                .padding(HLSpacing.md)
                .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.md).stroke(HLColor.separator, lineWidth: 1)
                }
                .onAppear {
                    if engine.portfolio.usedMargin > 0 {
                        taskStore.recordProgress(metric: "viewMarginUsage", value: 1)
                    }
                }

                // Open positions
                if !engine.positions.isEmpty {
                    VStack(alignment: .leading, spacing: HLSpacing.sm) {
                        Text("持仓")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)

                        ForEach(engine.positions) { pos in
                            positionRow(pos)
                        }
                    }
                    .padding(HLSpacing.md)
                    .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
                    .overlay {
                        RoundedRectangle(cornerRadius: HLRadius.md).stroke(HLColor.separator, lineWidth: 1)
                    }
                }

                // Open orders
                if !engine.openOrders.isEmpty {
                    VStack(alignment: .leading, spacing: HLSpacing.sm) {
                        Text("挂单")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)

                        ForEach(engine.openOrders) { order in
                            orderRow(order)
                        }
                    }
                    .padding(HLSpacing.md)
                    .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
                    .overlay {
                        RoundedRectangle(cornerRadius: HLRadius.md).stroke(HLColor.separator, lineWidth: 1)
                    }
                }

                // Reset button
                Button {
                    showResetAlert = true
                } label: {
                    Label("重置虚拟账户", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(HLColor.down)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                        .overlay {
                            RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.down.opacity(0.3), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .alert("确认重置", isPresented: $showResetAlert) {
                    Button("取消", role: .cancel) {}
                    Button("重置", role: .destructive) {
                        engine.resetAccount()
                    }
                } message: {
                    Text("将重置余额为 $10,000 并清除所有交易记录。此操作不可撤销。")
                }
            }
            .padding(HLSpacing.md)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Positions

    private var positionsTab: some View {
        ScrollView {
            if engine.positions.isEmpty {
                HLEmptyState(systemImage: "chart.line.uptrend.xyaxis", title: "暂无持仓", message: "去市场页虚拟下单后，持仓会显示在这里。")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 80)
            } else {
                LazyVStack(spacing: HLSpacing.sm) {
                    ForEach(engine.positions) { pos in
                        positionDetailRow(pos)
                            .onAppear {
                                // Feed task metrics for viewing margin usage and liquidation price
                                taskStore.recordProgress(metric: "viewMarginUsage", value: 1)
                                if pos.liquidationPrice != nil {
                                    taskStore.recordProgress(metric: "viewLiquidationPrice", value: 1)
                                }
                            }
                    }
                }
                .padding(HLSpacing.md)
            }
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - History

    private var historyTab: some View {
        ScrollView {
            if engine.tradeHistory.isEmpty {
                HLEmptyState(systemImage: "clock.arrow.circlepath", title: "暂无交易记录", message: "完成第一笔虚拟交易后，历史会显示在这里。")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 80)
            } else {
                LazyVStack(spacing: HLSpacing.sm) {
                    ForEach(engine.tradeHistory.prefix(100)) { trade in
                        tradeRow(trade)
                    }
                }
                .padding(HLSpacing.md)
            }
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Row builders

// statLine replaced by HLStatLine

    private func positionRow(_ pos: VirtualPosition) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: HLSpacing.sm) {
            VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                HStack(spacing: HLSpacing.xs) {
                    Text(pos.coin)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(HLColor.textPrimary)
                    Text(pos.direction)
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .foregroundStyle(pos.isLong ? HLColor.up : HLColor.down)
                }
                Text("Size: \(pos.size.formatted(.number.precision(.significantDigits(2...6))))")
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.textTertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: HLSpacing.xxs) {
                Text(pos.entryPrice.map { "$\($0.formatted(.number.precision(.significantDigits(2...7))))" } ?? "--")
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(HLColor.textPrimary)
                Text("开仓价")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(HLColor.textTertiary)
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private func positionDetailRow(_ pos: VirtualPosition) -> some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                    HStack(spacing: HLSpacing.xs) {
                        Text(pos.coin)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                        Text(pos.direction)
                            .font(.system(size: 13, weight: .regular, design: .monospaced))
                            .foregroundStyle(pos.isLong ? HLColor.up : HLColor.down)
                    }
                }
                Spacer()
                let livePrice = liveMids[pos.coin]
                Button {
                    if engine.closePosition(coin: pos.coin, currentPrice: livePrice ?? pos.entryPrice ?? 0) {
                        closeMessage = nil
                    } else {
                        closeMessage = engine.errorMessage ?? "平仓失败，请稍后重试。"
                    }
                } label: {
                    Text("平仓")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(livePrice == nil ? HLColor.textTertiary : HLColor.down)
                        .frame(width: 64, height: 32)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                        .overlay {
                            RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.down.opacity(0.3), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .disabled(livePrice == nil)
                .help(livePrice == nil ? "等待实时价格…" : "")
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: HLSpacing.sm), count: 2), spacing: HLSpacing.xs) {
                metricTile(title: "数量", value: pos.size.formatted(.number.precision(.significantDigits(2...6))))
                metricTile(title: "开仓价", value: pos.entryPrice.map { "$\($0.formatted(.number.precision(.significantDigits(2...7))))" } ?? "--")
                metricTile(title: "杠杆", value: "\(String(format: "%.1f", pos.leverage))x", valueColor: HLColor.mint)
                metricTile(title: "保证金", value: "$\(pos.marginUsed.formatted(.number.precision(.fractionLength(2))))")
                metricTile(title: "未实现盈亏", value: unrealizedText(for: pos), valueColor: unrealizedColor(for: pos))
                metricTile(title: "强平价", value: pos.liquidationPrice.map { "$\($0.formatted(.number.precision(.significantDigits(2...7))))" } ?? "--", valueColor: HLColor.warning)
                if let sl = pos.stopLossPrice {
                    metricTile(title: "止损", value: "$\(sl.formatted(.number.precision(.significantDigits(2...7))))", valueColor: HLColor.down)
                }
                if let tp = pos.takeProfitPrice {
                    metricTile(title: "止盈", value: "$\(tp.formatted(.number.precision(.significantDigits(2...7))))", valueColor: HLColor.up)
                }
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private func orderRow(_ order: VirtualOpenOrder) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: HLSpacing.sm) {
            VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                HStack(spacing: HLSpacing.xs) {
                    Text(order.coin)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(HLColor.textPrimary)
                    Text(order.side)
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .foregroundStyle(order.isBuy ? HLColor.up : HLColor.down)
                }
                Text("\(order.size.formatted(.number.precision(.significantDigits(2...6)))) @ \(order.limitPrice.formatted(.number.precision(.significantDigits(2...7))))")
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.textTertiary)
            }
            Spacer()
            Button {
                engine.cancelOrder(id: order.id)
            } label: {
                Text("撤单")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(HLColor.down)
                    .frame(width: 52, height: 28)
            }
            .buttonStyle(.plain)
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private func tradeRow(_ trade: VirtualTrade) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: HLSpacing.sm) {
            VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                HStack(spacing: HLSpacing.xs) {
                    Text(trade.coin)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(HLColor.textPrimary)
                    Text(trade.side)
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .foregroundStyle(trade.isBuy ? HLColor.up : HLColor.down)
                    Text(trade.tradeType)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(HLColor.textTertiary)
                    if trade.isLiquidated {
                        Text("强平")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(HLColor.down)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(HLColor.down.opacity(0.18), in: RoundedRectangle(cornerRadius: 3))
                    }
                }
                Text(trade.timestamp.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(HLColor.textTertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: HLSpacing.xxs) {
                if let pnl = trade.realizedPnL {
                    Text(pnlText(pnl))
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(HLColor.forChange(pnl))
                } else {
                    Text("$\(trade.price.formatted(.number.precision(.significantDigits(2...7))))")
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(HLColor.textPrimary)
                }
                Text(trade.size.formatted(.number.precision(.significantDigits(2...6))))
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.textSecondary)
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private func metricTile(title: String, value: String, valueColor: Color = HLColor.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: HLSpacing.xs) {
            Text(title)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(HLColor.textTertiary)
            Text(value)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(HLSpacing.sm)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private var returnText: String {
        let pct = engine.portfolio.returnPercent
        return pct.formatted(.percent.sign(strategy: .always()).precision(.fractionLength(2)))
    }

    private var winRateText: String {
        guard engine.portfolio.totalTrades > 0 else { return "N/A" }
        return engine.winRate.formatted(.percent.precision(.fractionLength(1)))
    }

    private func pnlText(_ value: Double) -> String {
        value.formatted(.currency(code: "USD").sign(strategy: .always()).precision(.fractionLength(2)))
    }
}

private enum PortfolioTab: String, CaseIterable, Identifiable {
    case overview
    case positions
    case history
    case journal
    case analytics

    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "概要"
        case .positions: return "持仓"
        case .history: return "历史"
        case .journal: return "日志"
        case .analytics: return "分析"
        }
    }
}


private extension PortfolioView {
    func unrealizedText(for pos: VirtualPosition) -> String {
        guard let price = liveMids[pos.coin] ?? pos.entryPrice,
              let pnl = engine.unrealizedPnL(for: pos.coin, currentPrice: price) else { return "--" }
        return pnlText(pnl)
    }

    func unrealizedColor(for pos: VirtualPosition) -> Color {
        guard let price = liveMids[pos.coin] ?? pos.entryPrice,
              let pnl = engine.unrealizedPnL(for: pos.coin, currentPrice: price) else { return HLColor.textPrimary }
        return HLColor.forChange(pnl)
    }
}
