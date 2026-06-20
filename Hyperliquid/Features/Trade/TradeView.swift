//
//  TradeView.swift
//  Hyperliquid
//
//  High-density native trade screen modeled after Hyperliquid mobile:
//  compact market header, ticket controls, live order book, and account tabs.
//

import SwiftUI

struct TradeView: View {
    @EnvironmentObject private var wallet: WalletManager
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
        .task(id: environment.rawValue) { await viewModel.load() }
        .task(id: "\(environment.rawValue)-\(wallet.accountAddress ?? "none")") {
            await viewModel.loadAccount(address: wallet.accountAddress)
        }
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
                TradeTopChrome(environment: environment, walletState: wallet.state)
                HLErrorState(message: message) {
                    Task { await viewModel.load() }
                }
            }
            .background(HLColor.background)

        case .loaded:
            if viewModel.sortedMarkets.isEmpty {
                VStack(spacing: 0) {
                    TradeTopChrome(environment: environment, walletState: wallet.state)
                    HLEmptyState(systemImage: "arrow.left.arrow.right",
                                 title: "No markets",
                                 message: "Perp metadata was empty for \(environment.displayName).")
                }
                .background(HLColor.background)
            } else {
                tradeSurface
            }
        }
    }

    private var loadingRows: some View {
        VStack(spacing: HLSpacing.sm) {
            ForEach(0..<8, id: \.self) { _ in
                HLSkeletonRow()
            }
        }
        .padding(HLSpacing.md)
    }

    private var tradeLoadingSurface: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    TradeTopChrome(environment: environment, walletState: wallet.state)
                    TradeMarketStripSkeleton()
                    HStack(alignment: .top, spacing: 0) {
                        TradeTicketSkeleton()
                            .frame(width: max(214, proxy.size.width * 0.63), alignment: .top)
                        Rectangle()
                            .fill(HLColor.separator)
                            .frame(width: 1)
                        DepthLadderSkeleton()
                            .frame(maxWidth: .infinity, alignment: .top)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .scrollIndicators(.hidden)
        }
        .background(HLColor.background)
    }

    private var tradeSurface: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    TradeTopChrome(environment: environment, walletState: wallet.state)
                    marketStrip
                    ticketAndBook(width: proxy.size.width)
                }
                .frame(maxWidth: .infinity, alignment: .top)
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

    private func ticketAndBook(width: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            TradeTicketPane(
                viewModel: viewModel,
                environment: environment,
                walletState: wallet.state,
                accountAddress: wallet.accountAddress,
                submitTitle: submitTitle,
                submitAction: submitOrder,
                leverageAction: submitLeverage,
                isolatedMarginAction: submitIsolatedMargin
            )
            .frame(width: max(214, width * 0.63), alignment: .top)

            Rectangle()
                .fill(HLColor.separator)
                .frame(width: 1)

            DepthLadderPane(
                orderBook: viewModel.orderBook,
                midPrice: viewModel.selectedMarket?.markPrice ?? viewModel.selectedMarket?.midPrice,
                status: viewModel.bookStatus
            )
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }

    private func submitOrder() {
        Task {
            let exchange = ExchangeService(environment: environment, signer: wallet)
            await viewModel.submit(
                environment: environment,
                walletState: wallet.state,
                exchange: exchange
            )
        }
    }

    private func submitLeverage() {
        Task {
            let exchange = ExchangeService(environment: environment, signer: wallet)
            await viewModel.updateLeverage(
                environment: environment,
                walletState: wallet.state,
                exchange: exchange
            )
        }
    }

    private func submitIsolatedMargin() {
        Task {
            let exchange = ExchangeService(environment: environment, signer: wallet)
            await viewModel.updateIsolatedMargin(
                environment: environment,
                walletState: wallet.state,
                exchange: exchange
            )
        }
    }

    private var submitTitle: String {
        if environment == .testnet { return viewModel.side == .buy ? "买入 / 做多" : "卖出 / 做空" }
        if case .agentReady = wallet.state {
            switch viewModel.orderKind {
            case .takeProfit: return "提交止盈"
            case .stopLoss: return "提交止损"
            case .limit, .market: return viewModel.side == .buy ? "买入 / 做多" : "卖出 / 做空"
            }
        }
        return "保证金不足"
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
}

private struct TradeTopChrome: View {
    @Environment(\.appChromeActions) private var chromeActions
    let environment: HyperliquidEnvironment
    let walletState: WalletManager.State

    var body: some View {
        HStack(spacing: 12) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .accessibilityLabel("Hyperliquid")

            Spacer()

            NetworkStatusMenu(environment: environment, walletState: walletState)

            IconButton(systemImage: "gearshape", action: chromeActions.openSettings)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }
}

private struct TradeMarketStripSkeleton: View {
    var body: some View {
        HStack(spacing: HLSpacing.sm) {
            Circle()
                .fill(HLColor.surfaceElevated)
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 104, height: 18)
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 34, height: 13)
            }
            .frame(width: 104, alignment: .leading)
            Spacer(minLength: HLSpacing.sm)
            VStack(alignment: .trailing, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 112, height: 26)
                RoundedRectangle(cornerRadius: 4)
                    .fill(HLColor.surfaceElevated)
                    .frame(width: 96, height: 14)
            }
            .frame(width: 118, alignment: .trailing)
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

private struct TradeTicketSkeleton: View {
    var body: some View {
        VStack(spacing: HLSpacing.sm) {
            skeletonBox(height: 36)
            skeletonBox(height: 44)
            skeletonLine(width: 150, height: 15, alignment: .trailing)
            skeletonBox(height: 44)
            skeletonBox(height: 44)
            skeletonBox(height: 42)
            skeletonBox(height: 34)
            skeletonBox(height: 46)
        }
        .padding(.horizontal, HLSpacing.sm)
        .padding(.vertical, 10)
    }

    private func skeletonBox(height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: HLRadius.sm)
            .fill(HLColor.surfaceElevated)
            .frame(height: height)
    }

    private func skeletonLine(width: CGFloat, height: CGFloat, alignment: Alignment) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(HLColor.surfaceElevated)
            .frame(width: width, height: height)
            .frame(maxWidth: .infinity, alignment: alignment)
    }
}

private struct DepthLadderSkeleton: View {
    var body: some View {
        VStack(spacing: 8) {
            ForEach(0..<18, id: \.self) { _ in
                HStack(spacing: HLSpacing.xs) {
                    RoundedRectangle(cornerRadius: 3)
                        .frame(width: 48, height: 12)
                    Spacer()
                    RoundedRectangle(cornerRadius: 3)
                        .frame(width: 42, height: 12)
                }
                .foregroundStyle(HLColor.surfaceElevated)
                .padding(.horizontal, HLSpacing.sm)
            }
        }
        .padding(.vertical, 12)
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
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }
}

private struct TradeTicketPane: View {
    @ObservedObject var viewModel: TradeViewModel
    let environment: HyperliquidEnvironment
    let walletState: WalletManager.State
    let accountAddress: String?
    let submitTitle: String
    let submitAction: () -> Void
    let leverageAction: () -> Void
    let isolatedMarginAction: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            topSelectors
            leverageControls
            isolatedMarginControls
            sideSelector
            inputRows
            toggles
            orderMetrics
            submitButton
            message
        }
        .padding(.horizontal, HLSpacing.sm)
        .padding(.vertical, 10)
    }

    private var topSelectors: some View {
        HStack(spacing: HLSpacing.sm) {
            MenuPicker(title: viewModel.orderKind.title) {
                Picker("Order Type", selection: $viewModel.orderKind) {
                    ForEach(OrderTicketKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
            }
        }
        .padding(.bottom, HLSpacing.sm)
    }

    private var leverageControls: some View {
        VStack(alignment: .leading, spacing: HLSpacing.xs) {
            HStack(spacing: HLSpacing.xs) {
                MenuPicker(title: viewModel.leverageMode.title) {
                    Picker("Margin Mode", selection: $viewModel.leverageMode) {
                        ForEach(LeverageMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                DenseInputRow(
                    title: "杠杆",
                    text: $viewModel.leverageText,
                    trailing: "x"
                )
                .frame(maxWidth: .infinity)

                Button(action: leverageAction) {
                    HStack(spacing: 4) {
                        if viewModel.isUpdatingLeverage {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(HLColor.background)
                        } else {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                        }
                    }
                    .foregroundStyle(HLColor.background)
                    .frame(width: 38, height: 32)
                    .background(leverageButtonColor, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                }
                .buttonStyle(.plain)
                .disabled(leverageDisabled)
                .accessibilityLabel("Update leverage")
            }

            HStack(spacing: HLSpacing.xs) {
                Text("最大")
                Text("\(viewModel.selectedMarket?.maxLeverage ?? 0)x")
                    .foregroundStyle(HLColor.mint)
                if let reason = leverageInlineReason {
                    Text("· \(reason)")
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
            .font(.system(size: 11, weight: .regular, design: .monospaced))
            .foregroundStyle(HLColor.textTertiary)
        }
        .padding(.bottom, HLSpacing.sm)
    }

    private var leverageDisabled: Bool {
        viewModel.leverageBlockingReason(environment: environment, walletState: walletState) != nil || viewModel.isUpdatingLeverage
    }

    private var leverageButtonColor: Color {
        leverageDisabled ? HLColor.textTertiary.opacity(0.35) : HLColor.mint
    }

    private var leverageInlineReason: String? {
        guard case .agentReady = walletState else { return nil }
        return viewModel.leverageValidationIssue
    }

    @ViewBuilder
    private var isolatedMarginControls: some View {
        if viewModel.leverageMode == .isolated {
            VStack(alignment: .leading, spacing: HLSpacing.xs) {
                HStack(spacing: HLSpacing.xs) {
                    MenuPicker(title: viewModel.isolatedMarginAdjustment.title) {
                        Picker("Isolated Margin", selection: $viewModel.isolatedMarginAdjustment) {
                            ForEach(IsolatedMarginAdjustment.allCases) { adjustment in
                                Text(adjustment.title).tag(adjustment)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    DenseInputRow(
                        title: "逐仓保证金",
                        text: $viewModel.isolatedMarginText,
                        trailing: "USDC"
                    )
                    .frame(maxWidth: .infinity)

                    Button(action: isolatedMarginAction) {
                        HStack(spacing: 4) {
                            if viewModel.isUpdatingIsolatedMargin {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(HLColor.background)
                            } else {
                                Image(systemName: "arrow.left.arrow.right")
                                    .font(.system(size: 11, weight: .bold))
                            }
                        }
                        .foregroundStyle(HLColor.background)
                        .frame(width: 38, height: 32)
                        .background(isolatedMarginButtonColor, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                    }
                    .buttonStyle(.plain)
                    .disabled(isolatedMarginDisabled)
                    .accessibilityLabel("Update isolated margin")
                }

                if let reason = isolatedMarginInlineReason {
                    Text(reason)
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundStyle(HLColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
            .padding(.bottom, HLSpacing.sm)
        }
    }

    private var isolatedMarginDisabled: Bool {
        viewModel.isolatedMarginBlockingReason(environment: environment, walletState: walletState) != nil || viewModel.isUpdatingIsolatedMargin
    }

    private var isolatedMarginButtonColor: Color {
        isolatedMarginDisabled ? HLColor.textTertiary.opacity(0.35) : HLColor.mint
    }

    private var isolatedMarginInlineReason: String? {
        guard case .agentReady = walletState else { return nil }
        return viewModel.isolatedMarginValidationIssue
    }

    private var sideSelector: some View {
        HStack(spacing: 0) {
            SideButton(title: "买入 / 做多", isSelected: viewModel.side == .buy, color: HLColor.mint) {
                viewModel.side = .buy
            }
            SideButton(title: "卖出 / 做空", isSelected: viewModel.side == .sell, color: HLColor.textPrimary) {
                viewModel.side = .sell
            }
        }
        .frame(height: 44)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        .padding(.bottom, 10)
    }

    private var inputRows: some View {
        VStack(spacing: HLSpacing.sm) {
            if viewModel.orderKind == .limit {
                DenseInputRow(
                    title: "价格 (USDC)",
                    text: $viewModel.priceText,
                    trailing: "Mid"
                )
            } else if viewModel.orderKind.isTrigger {
                DenseInputRow(
                    title: "触发价",
                    text: $viewModel.triggerPriceText,
                    trailing: "USDC"
                )
                DenseInputRow(
                    title: "滑点",
                    text: $viewModel.slippageText,
                    trailing: "%"
                )
            } else {
                DenseInputRow(
                    title: "滑点",
                    text: $viewModel.slippageText,
                    trailing: "%"
                )
            }

            DenseInputRow(
                title: "数量",
                text: $viewModel.sizeText,
                trailing: "USDC"
            )
        }
        .padding(.bottom, HLSpacing.sm)
    }

    private var toggles: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            if viewModel.orderKind.isTrigger {
                HStack {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(HLColor.mint)
                    Text("TP/SL 触发单强制只减仓，按触发价和滑点生成市价触发单。")
                        .font(HLFont.caption)
                        .foregroundStyle(HLColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                ToggleRow(title: "只减仓", isOn: $viewModel.reduceOnly)

                if viewModel.orderKind == .limit {
                    HStack {
                        Spacer()
                        Text("TIF")
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .foregroundStyle(HLColor.textSecondary)
                            .overlay(alignment: .bottom) {
                                Rectangle()
                                    .fill(HLColor.textTertiary.opacity(0.8))
                                    .frame(height: 1)
                                    .offset(y: 3)
                            }
                        Picker("TIF", selection: $viewModel.tif) {
                            ForEach(TimeInForce.allCases) { tif in
                                Text(tif.title).tag(tif)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(HLColor.textPrimary)
                    }
                    .frame(height: 24)
                }
            }
        }
        .padding(.bottom, HLSpacing.sm)
    }

    private var orderMetrics: some View {
        VStack(spacing: HLSpacing.xs) {
            EstimateRow(title: "可用余额", value: accountBalanceText)
            EstimateRow(title: "当前仓位", value: currentPositionText)
            EstimateRow(title: "预估价格", value: formatNumber(viewModel.effectivePrice))
            EstimateRow(title: "订单价值", value: formatUSD(viewModel.notional))
            if let risk = viewModel.orderRiskEstimate {
                EstimateRow(title: "开仓保证金", value: formatUSD(risk.initialMarginRequired))
                EstimateRow(title: "维持保证金", value: maintenanceMarginText(risk))
                EstimateRow(title: "强平估算", value: liquidationText(risk))
            }
            if let estimate = viewModel.orderBookFillEstimate {
                EstimateRow(title: "簿内均价", value: formatNumber(estimate.averagePrice))
                EstimateRow(title: "簿内滑点", value: formatSignedPercent(estimate.slippageFraction))
                EstimateRow(title: "深度覆盖", value: formatFillCoverage(estimate))
            } else if viewModel.orderKind.isTrigger {
                EstimateRow(title: "滑点风险", value: "触发后按当时订单簿成交")
            }
            EstimateRow(title: "最大杠杆", value: "\(viewModel.selectedMarket?.maxLeverage ?? 0)x")
            if viewModel.accountStateMessage != nil {
                EstimateRow(title: "账户状态", value: "暂不可用")
            } else if viewModel.isLoadingAccountState {
                EstimateRow(title: "账户状态", value: "同步中")
            }
        }
        .padding(.vertical, HLSpacing.sm)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }

    private var accountBalanceText: String {
        guard accountAddress != nil else { return "未连接" }
        if viewModel.isLoadingAccountState, viewModel.availableBalance == nil { return "同步中" }
        return formatUSD(viewModel.availableBalance)
    }

    private var currentPositionText: String {
        guard accountAddress != nil else { return "未连接" }
        guard let position = viewModel.selectedPosition else { return "无" }
        let direction = position.size >= 0 ? "Long" : "Short"
        let size = abs(position.size).formatted(.number.precision(.significantDigits(1...8)))
        return "\(direction) \(size)"
    }

    private var submitButton: some View {
        let disabled = viewModel.blockingReason(environment: environment, walletState: walletState) != nil || viewModel.isSubmitting

        return Button(action: submitAction) {
            HStack {
                if viewModel.isSubmitting {
                    ProgressView()
                        .tint(HLColor.background)
                }
                Text(submitTitle)
                    .font(HLFont.headline)
                    .foregroundStyle(HLColor.background)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(submitColor.opacity(disabled ? 0.38 : 1), in: RoundedRectangle(cornerRadius: HLRadius.sm))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    @ViewBuilder
    private var message: some View {
        if let submissionMessage = viewModel.submissionMessage {
            Text(submissionMessage)
                .font(HLFont.caption)
                .foregroundStyle(HLColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, HLSpacing.sm)
        } else if let reason = viewModel.blockingReason(environment: environment, walletState: walletState) {
            Text(reason)
                .font(HLFont.caption)
                .foregroundStyle(HLColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, HLSpacing.sm)
        }
    }

    private var submitColor: Color {
        viewModel.side == .buy ? HLColor.mint : HLColor.down
    }

    private func formatUSD(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.currency(code: "USD").precision(.fractionLength(2)))
    }

    private func formatNumber(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.number.precision(.significantDigits(2...8)))
    }

    private func formatSignedPercent(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.percent.sign(strategy: .always()).precision(.fractionLength(2)))
    }

    private func formatFillCoverage(_ estimate: OrderBookFillEstimate) -> String {
        let coverage = estimate.fillFraction.formatted(.percent.precision(.fractionLength(0)))
        return estimate.isFullyCovered ? coverage : "\(coverage) 部分"
    }

    private func maintenanceMarginText(_ risk: OrderRiskEstimate) -> String {
        let value = formatUSD(risk.maintenanceMarginRequired)
        guard let maxLeverage = risk.maxLeverageAtTier else { return value }
        return "\(value) · tier \(maxLeverage)x"
    }

    private func liquidationText(_ risk: OrderRiskEstimate) -> String {
        if let price = risk.liquidationPrice {
            return "\(formatNumber(price)) · \(risk.liquidationNote)"
        }
        return risk.liquidationNote
    }
}

private struct MenuPicker<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        Menu {
            content
        } label: {
            HStack(spacing: HLSpacing.xs) {
                Text(title)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(HLColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.plain)
    }
}

private struct SideButton: View {
    let title: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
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
}

private struct DenseInputRow: View {
    let title: String
    @Binding var text: String
    let trailing: String

    var body: some View {
        HStack(spacing: HLSpacing.xs) {
            Text(title)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Spacer(minLength: HLSpacing.xs)

            TextField("0", text: $text)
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
            RoundedRectangle(cornerRadius: HLRadius.sm)
                .stroke(HLColor.separator, lineWidth: 1)
        }
    }
}

private struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: HLSpacing.sm) {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isOn ? HLColor.mint : HLColor.separator, lineWidth: 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(isOn ? HLColor.mint.opacity(0.18) : Color.clear)
                    )
                    .overlay {
                        if isOn {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(HLColor.mint)
                        }
                    }
                    .frame(width: 24, height: 24)

            Text(title)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(HLColor.textPrimary)
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .frame(height: 26)
    }
}

private struct EstimateRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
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
            header
            ladder
            tickSize
        }
        .padding(.horizontal, HLSpacing.sm)
        .padding(.top, 10)
    }

    private var header: some View {
        VStack(spacing: HLSpacing.xs) {
            HStack {
                Text("价格")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("数量")
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 13, weight: .regular, design: .monospaced))
            .foregroundStyle(HLColor.textSecondary)

            HStack(spacing: HLSpacing.xs) {
                Circle()
                    .fill(status == .live ? HLColor.mint : HLColor.warning)
                    .frame(width: 6, height: 6)
                Text(status.title)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(HLColor.textTertiary)
                Spacer()
            }
        }
        .padding(.bottom, HLSpacing.xs)
    }

    private var ladder: some View {
        VStack(spacing: 2) {
            if asks.isEmpty && bids.isEmpty {
                ForEach(0..<12, id: \.self) { _ in
                    DepthPlaceholderRow()
                }
            } else {
                ForEach(asks, id: \.self) { ask in
                    DepthRow(level: ask, maxSize: maxSize, color: HLColor.down)
                }

                Text(midText)
                    .font(.system(size: 22, weight: .medium, design: .monospaced))
                    .foregroundStyle(HLColor.down)
                    .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                    .contentTransition(.numericText())

                ForEach(bids, id: \.self) { bid in
                    DepthRow(level: bid, maxSize: maxSize, color: HLColor.up)
                }
            }
        }
    }

    private var tickSize: some View {
        HStack {
            Text("0.00001")
                .font(.system(size: 13, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
        }
        .frame(height: 36)
        .padding(.top, HLSpacing.xs)
    }

    private var midText: String {
        guard let midPrice else { return "$--" }
        return "$\(midPrice.formatted(.number.precision(.significantDigits(2...7))))"
    }
}

private struct DepthRow: View {
    let level: BookLevel
    let maxSize: Double
    let color: Color

    var body: some View {
        ZStack(alignment: .trailing) {
            GeometryReader { proxy in
                Rectangle()
                    .fill(color.opacity(0.18))
                    .frame(width: max(3, proxy.size.width * CGFloat(level.size / max(maxSize, 1))))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            HStack(spacing: HLSpacing.xs) {
                Text(priceText)
                    .foregroundStyle(color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(sizeText)
                    .foregroundStyle(HLColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 13, weight: .regular, design: .monospaced))
            .padding(.horizontal, HLSpacing.xs)
        }
        .frame(height: 32)
    }

    private var priceText: String {
        level.price.formatted(.number.precision(.significantDigits(2...7)))
    }

    private var sizeText: String {
        level.size.formatted(.number.precision(.significantDigits(1...4)))
    }
}

private struct DepthPlaceholderRow: View {
    var body: some View {
        HStack {
            RoundedRectangle(cornerRadius: 2)
                .fill(HLColor.surfaceElevated)
                .frame(width: 58, height: 10)
            Spacer()
            RoundedRectangle(cornerRadius: 2)
                .fill(HLColor.surfaceElevated)
                .frame(width: 48, height: 10)
        }
        .frame(height: 32)
    }
}

#Preview {
    TradeView(environment: .testnet)
        .environmentObject(WalletManager())
        .preferredColorScheme(.dark)
}
