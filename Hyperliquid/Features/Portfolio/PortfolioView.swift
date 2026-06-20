//
//  PortfolioView.swift
//  HyperExchange
//
//  Virtual portfolio with P&L tracking, trade history, and learning stats.
//

import SwiftUI

struct PortfolioView: View {
    @EnvironmentObject private var engine: VirtualTradingEngine
    @State private var selectedTab: PortfolioTab = .overview
    @State private var showResetAlert = false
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
        }
    }

    // MARK: - Overview

    private var overviewTab: some View {
        ScrollView {
            VStack(spacing: HLSpacing.md) {
                // Stats card
                VStack(spacing: 22) {
                    statLine(title: "初始余额", value: engine.portfolio.startingBalance.formatted(.currency(code: "USD").precision(.fractionLength(0))))
                    statLine(title: "当前余额", value: engine.portfolio.currentBalance.formatted(.currency(code: "USD").precision(.fractionLength(2))))
                    statLine(title: "总盈亏", value: pnlText(engine.portfolio.totalPnL), valueColor: HLColor.forChange(engine.portfolio.totalPnL))
                    statLine(title: "收益率", value: returnText, valueColor: HLColor.forChange(engine.portfolio.returnPercent))
                    statLine(title: "总交易次数", value: "\(engine.portfolio.totalTrades)")
                    statLine(title: "胜率", value: winRateText)
                }
                .padding(HLSpacing.md)
                .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.md).stroke(HLColor.separator, lineWidth: 1)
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

    private func statLine(title: String, value: String, valueColor: Color = HLColor.textPrimary) -> some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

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
                Button {
                    _ = engine.closePosition(coin: pos.coin, currentPrice: pos.entryPrice ?? 0)
                } label: {
                    Text("平仓")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(HLColor.down)
                        .frame(width: 64, height: 32)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                        .overlay {
                            RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.down.opacity(0.3), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: HLSpacing.sm), count: 2), spacing: HLSpacing.xs) {
                metricTile(title: "数量", value: pos.size.formatted(.number.precision(.significantDigits(2...6))))
                metricTile(title: "开仓价", value: pos.entryPrice.map { "$\($0.formatted(.number.precision(.significantDigits(2...7))))" } ?? "--")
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
                }
                Text(trade.timestamp.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(HLColor.textTertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: HLSpacing.xxs) {
                Text("$\(trade.price.formatted(.number.precision(.significantDigits(2...7))))")
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(HLColor.textPrimary)
                Text(trade.size.formatted(.number.precision(.significantDigits(2...6))))
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.textSecondary)
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private func metricTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: HLSpacing.xs) {
            Text(title)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(HLColor.textTertiary)
            Text(value)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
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

    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "概要"
        case .positions: return "持仓"
        case .history: return "历史"
        }
    }
}
