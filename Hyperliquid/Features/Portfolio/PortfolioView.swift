//
//  PortfolioView.swift
//  Hyperliquid
//
//  Read-only account equity and positions from `clearinghouseState`.
//

import SwiftUI

struct PortfolioView: View {
    @EnvironmentObject private var wallet: WalletManager
    @StateObject private var viewModel: PortfolioViewModel
    @State private var pendingClosePosition: PerpPosition?
    @State private var pendingModifyOrder: OpenOrder?
    private let environment: HyperliquidEnvironment

    init(environment: HyperliquidEnvironment = .mainnet) {
        self.environment = environment
        _viewModel = StateObject(
            wrappedValue: PortfolioViewModel(
                info: InfoService(environment: environment),
                webSocket: HyperliquidWebSocket(environment: environment)
            )
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                AccountTopChrome(
                    environment: environment,
                    address: wallet.accountAddress,
                    liveStatus: viewModel.liveStatus
                )
                content
            }
            .background(HLColor.background)
            .toolbar(.hidden, for: .navigationBar)
        }
        .task(id: wallet.accountAddress) {
            await viewModel.load(address: wallet.accountAddress)
        }
        .alert(item: $pendingClosePosition) { position in
            Alert(
                title: Text("确认平仓 \(position.coin)"),
                message: Text("将发送 reduce-only IOC 反向订单，仅在 Testnet 执行。签名前会要求 Face ID / Touch ID。"),
                primaryButton: .destructive(Text("平仓")) {
                    closePosition(position)
                },
                secondaryButton: .cancel(Text("取消"))
            )
        }
        .sheet(item: $pendingModifyOrder) { order in
            ModifyOrderSheet(
                order: order,
                isSubmitting: viewModel.modifyingOrderID == order.orderID
            ) { priceText, sizeText, tif in
                await modifyOrder(order, priceText: priceText, sizeText: sizeText, tif: tif)
            }
            .presentationDetents([.height(360)])
            .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let address = wallet.accountAddress {
            switch viewModel.phase {
            case .idle, .loading:
                accountLoading

            case .loaded(let data):
                AccountOverviewContent(
                    data: data,
                    address: address,
                    canCancelOrders: canCancelOrders,
                    cancellingOrderID: viewModel.cancellingOrderID,
                    cancelMessage: viewModel.cancelMessage,
                    cancelOrder: cancelOrder,
                    canModifyOrders: canCancelOrders,
                    modifyingOrderID: viewModel.modifyingOrderID,
                    modifyMessage: viewModel.modifyMessage,
                    requestModifyOrder: { pendingModifyOrder = $0 },
                    canClosePositions: canClosePositions,
                    closingPositionCoin: viewModel.closingPositionCoin,
                    closePositionMessage: viewModel.closePositionMessage,
                    requestClosePosition: { pendingClosePosition = $0 },
                    reload: { await viewModel.load(address: wallet.accountAddress) }
                )

            case .failed(let message):
                HLErrorState(message: message) {
                    Task { await viewModel.load(address: wallet.accountAddress) }
                }
            }
        } else {
            AccountDisconnectedContent()
        }
    }

    private var accountLoading: some View {
        VStack(spacing: HLSpacing.md) {
            ForEach(0..<6, id: \.self) { _ in
                HLSkeletonRow()
            }
            Spacer()
            AccountActionDock(isConnected: false)
        }
        .padding(HLSpacing.md)
    }

    private var canCancelOrders: Bool {
        guard environment == .testnet else { return false }
        if case .agentReady = wallet.state { return true }
        return false
    }

    private var canClosePositions: Bool {
        canCancelOrders
    }

    private func cancelOrder(_ order: OpenOrder) {
        Task {
            let exchange = ExchangeService(environment: environment, signer: wallet)
            await viewModel.cancelOpenOrder(
                order,
                environment: environment,
                walletState: wallet.state,
                exchange: exchange
            )
        }
    }

    private func modifyOrder(_ order: OpenOrder, priceText: String, sizeText: String, tif: TimeInForce) async -> Bool {
        let exchange = ExchangeService(environment: environment, signer: wallet)
        return await viewModel.modifyOpenOrder(
            order,
            priceText: priceText,
            sizeText: sizeText,
            tif: tif,
            environment: environment,
            walletState: wallet.state,
            exchange: exchange
        )
    }

    private func closePosition(_ position: PerpPosition) {
        Task {
            let exchange = ExchangeService(environment: environment, signer: wallet)
            await viewModel.closePosition(
                position,
                environment: environment,
                walletState: wallet.state,
                exchange: exchange
            )
        }
    }
}

private struct AccountTopChrome: View {
    @Environment(\.appChromeActions) private var chromeActions
    let environment: HyperliquidEnvironment
    let address: String?
    let liveStatus: LiveMarketStatus

    var body: some View {
        HStack(spacing: 12) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .accessibilityLabel("Hyperliquid")

            Spacer()

            HStack(spacing: HLSpacing.sm) {
                Text(address.map(shortAddress) ?? "\(environment.displayName) Locked")
                    .font(HLFont.priceCell)
                    .foregroundStyle(HLColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HLColor.textSecondary)
            }
            .frame(width: 138, height: 44)
            .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
            .overlay {
                RoundedRectangle(cornerRadius: HLRadius.sm)
                    .stroke(HLColor.separator, lineWidth: 1)
            }

            AccountChromeButton(systemImage: "gearshape", action: chromeActions.openSettings)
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

    private func shortAddress(_ address: String) -> String {
        guard address.count > 12 else { return address }
        return "\(address.prefix(6))...\(address.suffix(4))"
    }
}

private struct AccountChromeButton: View {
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

private struct AccountOverviewContent: View {
    let data: PortfolioData
    let address: String
    let canCancelOrders: Bool
    let cancellingOrderID: Int64?
    let cancelMessage: String?
    let cancelOrder: (OpenOrder) -> Void
    let canModifyOrders: Bool
    let modifyingOrderID: Int64?
    let modifyMessage: String?
    let requestModifyOrder: (OpenOrder) -> Void
    let canClosePositions: Bool
    let closingPositionCoin: String?
    let closePositionMessage: String?
    let requestClosePosition: (PerpPosition) -> Void
    let reload: () async -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    AccountOverviewPanel(account: data.account)
                        .frame(minHeight: max(510, proxy.size.height - 180), alignment: .top)

                    if !data.account.activePositions.isEmpty {
                        PositionsPanel(
                            positions: data.account.activePositions,
                            canClose: canClosePositions,
                            closingPositionCoin: closingPositionCoin,
                            closePositionMessage: closePositionMessage,
                            requestClosePosition: requestClosePosition
                        )
                            .padding(.horizontal, HLSpacing.md)
                            .padding(.bottom, HLSpacing.md)
                    }

                    if !data.openOrders.isEmpty {
                        OpenOrdersPanel(
                            orders: data.openOrders,
                            canCancel: canCancelOrders,
                            cancellingOrderID: cancellingOrderID,
                            cancelMessage: cancelMessage,
                            cancelOrder: cancelOrder,
                            canModify: canModifyOrders,
                            modifyingOrderID: modifyingOrderID,
                            modifyMessage: modifyMessage,
                            requestModifyOrder: requestModifyOrder
                        )
                            .padding(.horizontal, HLSpacing.md)
                            .padding(.bottom, HLSpacing.md)
                    }

                    if !data.fills.isEmpty {
                        RecentFillsPanel(fills: data.fills)
                            .padding(.horizontal, HLSpacing.md)
                            .padding(.bottom, HLSpacing.md)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .refreshable { await reload() }
            .safeAreaInset(edge: .bottom) {
                AccountActionDock(isConnected: true)
                    .background(HLColor.background)
            }
        }
    }
}

private struct AccountOverviewPanel: View {
    let account: AccountState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("统一账户概要")
                .font(.system(.title3, design: .default, weight: .semibold))
                .foregroundStyle(HLColor.textPrimary)
                .padding(.top, 26)
                .padding(.bottom, 28)

            VStack(spacing: 22) {
                AccountMetricLine(
                    title: "统一账户比率",
                    value: percent(unifiedAccountRatio),
                    valueColor: HLColor.mint,
                    showsGauge: true
                )
                AccountMetricLine(title: "投资组合价值", value: currency(account.marginSummary.accountValue))
                AccountMetricLine(
                    title: "未实现盈亏",
                    value: currency(accountUnrealizedPnl),
                    valueColor: HLColor.forChange(accountUnrealizedPnl ?? 0)
                )
                AccountMetricLine(title: "合约维持保证金", value: currency(account.crossMaintenanceMarginUsed))
                AccountMetricLine(title: "统一账户杠杆", value: leverageText)
            }

            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
                .padding(.top, 26)

            Spacer(minLength: 260)
        }
        .padding(HLSpacing.md)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var accountUnrealizedPnl: Double? {
        let values = account.activePositions.compactMap(\.unrealizedPnl)
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +)
    }

    private var unifiedAccountRatio: Double? {
        guard let accountValue = account.marginSummary.accountValue, accountValue > 0 else { return 0 }
        return (account.marginSummary.totalMarginUsed ?? 0) / accountValue
    }

    private var leverageText: String {
        guard let accountValue = account.marginSummary.accountValue, accountValue > 0 else { return "0.00x" }
        let notional = account.marginSummary.totalNotionalPosition ?? 0
        return "\((notional / accountValue).formatted(.number.precision(.fractionLength(2))))x"
    }
}

private struct AccountMetricLine: View {
    let title: String
    let value: String
    var valueColor: Color = HLColor.textPrimary
    var showsGauge = false

    var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(.title3, design: .default, weight: .semibold))
                .foregroundStyle(HLColor.textSecondary)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(HLColor.textSecondary.opacity(0.6))
                        .frame(height: 1)
                        .offset(y: 3)
                }

            Spacer(minLength: HLSpacing.md)

            HStack(spacing: HLSpacing.sm) {
                if showsGauge {
                    AccountRatioGauge()
                }
                Text(value)
                    .font(.system(.title3, design: .monospaced, weight: .medium))
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())
            }
        }
    }
}

private struct AccountRatioGauge: View {
    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.55, to: 0.95)
                .stroke(HLColor.mint, style: StrokeStyle(lineWidth: 6, lineCap: .butt))
                .rotationEffect(.degrees(180))
            Circle()
                .trim(from: 0.95, to: 1.10)
                .stroke(HLColor.down.opacity(0.8), style: StrokeStyle(lineWidth: 6, lineCap: .butt))
                .rotationEffect(.degrees(180))
        }
        .frame(width: 32, height: 22)
    }
}

private struct AccountActionDock: View {
    let isConnected: Bool

    var body: some View {
        VStack(spacing: HLSpacing.sm) {
            UnavailableAccountAction(title: "存款", isPrimary: true)

            HStack(spacing: HLSpacing.sm) {
                UnavailableAccountAction(title: "合约 ↔ 现货")
                UnavailableAccountAction(title: "提款")
            }
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.top, HLSpacing.sm)
        .padding(.bottom, HLSpacing.md)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }
}

private struct UnavailableAccountAction: View {
    let title: String
    var isPrimary = false

    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(HLFont.headline)
            Text("未接入")
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(isPrimary ? HLColor.background.opacity(0.58) : HLColor.textTertiary)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(background, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.sm)
                .stroke(stroke, lineWidth: 1)
        }
        .accessibilityLabel("\(title) not implemented")
    }

    private var background: Color {
        isPrimary ? HLColor.mint.opacity(0.32) : HLColor.surface.opacity(0.58)
    }

    private var stroke: Color {
        isPrimary ? HLColor.mint.opacity(0.28) : HLColor.separator
    }
}

private struct AccountDisconnectedContent: View {
    var body: some View {
        VStack(spacing: 0) {
            AccountOverviewPlaceholder()
            Spacer()
            AccountActionDock(isConnected: false)
        }
    }
}

private struct AccountOverviewPlaceholder: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("统一账户概要")
                .font(.system(.title3, design: .default, weight: .semibold))
                .foregroundStyle(HLColor.textPrimary)
                .padding(.top, 26)
                .padding(.bottom, 28)

            VStack(spacing: 22) {
                AccountMetricLine(title: "统一账户比率", value: "0.00%", valueColor: HLColor.mint, showsGauge: true)
                AccountMetricLine(title: "投资组合价值", value: "$0.00")
                AccountMetricLine(title: "未实现盈亏", value: "$0.00")
                AccountMetricLine(title: "合约维持保证金", value: "$0.00")
                AccountMetricLine(title: "统一账户杠杆", value: "0.00x")
            }

            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
                .padding(.top, 26)

            Text("在 Settings 粘贴只读地址后会加载真实账户数据。")
                .font(HLFont.caption)
                .foregroundStyle(HLColor.textTertiary)
                .padding(.top, HLSpacing.md)
        }
        .padding(HLSpacing.md)
    }
}

private struct OpenOrdersPanel: View {
    let orders: [OpenOrder]
    let canCancel: Bool
    let cancellingOrderID: Int64?
    let cancelMessage: String?
    let cancelOrder: (OpenOrder) -> Void
    let canModify: Bool
    let modifyingOrderID: Int64?
    let modifyMessage: String?
    let requestModifyOrder: (OpenOrder) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            PanelTitle(title: "Open Orders", count: orders.count)

            if let cancelMessage {
                Text(cancelMessage)
                    .font(HLFont.caption)
                    .foregroundStyle(HLColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let modifyMessage {
                Text(modifyMessage)
                    .font(HLFont.caption)
                    .foregroundStyle(HLColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if orders.isEmpty {
                InlineEmptyRow(systemImage: "list.bullet.rectangle", title: "No open orders")
            } else {
                VStack(spacing: HLSpacing.sm) {
                    ForEach(orders.prefix(12)) { order in
                        OpenOrderRow(
                            order: order,
                            canCancel: canCancel,
                            isCancelling: cancellingOrderID == order.orderID,
                            cancelOrder: { cancelOrder(order) },
                            canModify: canModify,
                            isModifying: modifyingOrderID == order.orderID,
                            requestModifyOrder: { requestModifyOrder(order) }
                        )
                    }
                }
            }
        }
        .padding(HLSpacing.md)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
    }
}

private struct OpenOrderRow: View {
    let order: OpenOrder
    let canCancel: Bool
    let isCancelling: Bool
    let cancelOrder: () -> Void
    let canModify: Bool
    let isModifying: Bool
    let requestModifyOrder: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: HLSpacing.sm) {
            VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                HStack(spacing: HLSpacing.xs) {
                    Text(order.coin)
                        .font(HLFont.headline)
                        .foregroundStyle(HLColor.textPrimary)
                    Text(order.side.title)
                        .font(HLFont.numberCaption)
                        .foregroundStyle(sideColor(order.side))
                }
                Text(orderDate(order.date))
                    .font(HLFont.numberCaption)
                    .foregroundStyle(HLColor.textTertiary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: HLSpacing.xxs) {
                Text(price(order.limitPrice))
                    .font(HLFont.priceCell)
                    .foregroundStyle(HLColor.textPrimary)
                Text(sizeText(order.size ?? order.originalSize))
                    .font(HLFont.numberCaption)
                    .foregroundStyle(HLColor.textSecondary)
            }

            if canModify || canCancel {
                HStack(spacing: HLSpacing.xs) {
                    if canModify {
                        Button(action: requestModifyOrder) {
                            if isModifying {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(HLColor.mint)
                                    .frame(width: 44, height: 28)
                            } else {
                                Text("改单")
                                    .font(HLFont.numberCaption)
                                    .foregroundStyle(HLColor.mint)
                                    .frame(width: 44, height: 28)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(isModifying || isCancelling)
                        .accessibilityLabel("Modify \(order.coin) order \(order.orderID)")
                    }

                    if canCancel {
                        cancelButton
                    }
                }
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private var cancelButton: some View {
        Button(action: cancelOrder) {
            if isCancelling {
                ProgressView()
                    .controlSize(.mini)
                    .tint(HLColor.down)
                    .frame(width: 44, height: 28)
            } else {
                Text("撤单")
                    .font(HLFont.numberCaption)
                    .foregroundStyle(HLColor.down)
                    .frame(width: 44, height: 28)
            }
        }
        .buttonStyle(.plain)
        .disabled(isCancelling || isModifying)
        .accessibilityLabel("Cancel \(order.coin) order \(order.orderID)")
    }
}

private struct ModifyOrderSheet: View {
    @Environment(\.dismiss) private var dismiss
    let order: OpenOrder
    let isSubmitting: Bool
    let submit: (String, String, TimeInForce) async -> Bool
    @State private var priceText: String
    @State private var sizeText: String
    @State private var tif: TimeInForce = .alo

    init(
        order: OpenOrder,
        isSubmitting: Bool,
        submit: @escaping (String, String, TimeInForce) async -> Bool
    ) {
        self.order = order
        self.isSubmitting = isSubmitting
        self.submit = submit
        _priceText = State(initialValue: Self.initialNumberText(order.limitPrice))
        _sizeText = State(initialValue: Self.initialNumberText(order.size ?? order.originalSize))
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: HLSpacing.md) {
                HStack {
                    VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                        Text(order.coin)
                            .font(HLFont.headline)
                            .foregroundStyle(HLColor.textPrimary)
                        Text("\(order.side.title) · oid \(order.orderID)")
                            .font(HLFont.numberCaption)
                            .foregroundStyle(HLColor.textSecondary)
                    }
                    Spacer()
                }

                VStack(spacing: HLSpacing.sm) {
                    ModifyField(title: "Price", text: $priceText)
                    ModifyField(title: "Size", text: $sizeText)
                    Picker("TIF", selection: $tif) {
                        Text(TimeInForce.alo.title).tag(TimeInForce.alo)
                        Text(TimeInForce.gtc.title).tag(TimeInForce.gtc)
                    }
                    .pickerStyle(.segmented)
                    .tint(HLColor.mint)
                }

                Spacer()

                Button {
                    Task {
                        let didModify = await submit(priceText, sizeText, tif)
                        if didModify {
                            dismiss()
                        }
                    }
                } label: {
                    if isSubmitting {
                        ProgressView()
                            .tint(HLColor.background)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    } else {
                        Text("提交改单")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    }
                }
                .foregroundStyle(HLColor.background)
                .background(canSubmit ? HLColor.mint : HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .buttonStyle(.plain)
                .disabled(!canSubmit || isSubmitting)
            }
            .padding(HLSpacing.md)
            .background(HLColor.background)
            .navigationTitle("改单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") {
                        dismiss()
                    }
                    .foregroundStyle(HLColor.textSecondary)
                }
            }
        }
    }

    private var canSubmit: Bool {
        Self.decimalValue(priceText).map { $0 > 0 } == true &&
        Self.decimalValue(sizeText).map { $0 > 0 } == true
    }

    private static func initialNumberText(_ value: Double?) -> String {
        guard let value else { return "" }
        return value.formatted(.number.precision(.significantDigits(2...8)).grouping(.never))
    }

    private static func decimalValue(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "")
        return normalized.isEmpty ? nil : Double(normalized)
    }
}

private struct ModifyField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        HStack {
            Text(title)
                .font(HLFont.caption)
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
        }
        .padding(.horizontal, HLSpacing.sm)
        .frame(height: 44)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}

private struct RecentFillsPanel: View {
    let fills: [UserFill]

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            PanelTitle(title: "Recent Fills", count: fills.count)

            if fills.isEmpty {
                InlineEmptyRow(systemImage: "clock.arrow.circlepath", title: "No recent fills")
            } else {
                VStack(spacing: HLSpacing.sm) {
                    ForEach(fills.prefix(16)) { fill in
                        FillRow(fill: fill)
                    }
                }
            }
        }
        .padding(HLSpacing.md)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
    }
}

private struct FillRow: View {
    let fill: UserFill

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                    HStack(spacing: HLSpacing.xs) {
                        Text(fill.coin)
                            .font(HLFont.headline)
                            .foregroundStyle(HLColor.textPrimary)
                        Text(fill.side.title)
                            .font(HLFont.numberCaption)
                            .foregroundStyle(sideColor(fill.side))
                    }
                    Text(fill.direction)
                        .font(HLFont.numberCaption)
                        .foregroundStyle(HLColor.textTertiary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: HLSpacing.xxs) {
                    Text(price(fill.price))
                        .font(HLFont.priceCell)
                        .foregroundStyle(HLColor.textPrimary)
                    Text(sizeText(fill.size))
                        .font(HLFont.numberCaption)
                        .foregroundStyle(HLColor.textSecondary)
                }
            }

            HStack {
                Text(orderDate(fill.date))
                Spacer()
                Text("PnL \(currency(fill.closedPnl))")
                if let fee = fill.fee {
                    Text("Fee \(fee.formatted(.number.precision(.significantDigits(1...4)))) \(fill.feeToken ?? "")")
                }
            }
            .font(HLFont.numberCaption)
            .foregroundStyle(HLColor.textTertiary)
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}

private struct PanelTitle: View {
    let title: String
    let count: Int

    var body: some View {
        HStack {
            Text(title)
                .font(HLFont.headline)
                .foregroundStyle(HLColor.textPrimary)
            Spacer()
            Text("\(count)")
                .font(HLFont.numberCaption)
                .foregroundStyle(HLColor.textTertiary)
        }
    }
}

private struct InlineEmptyRow: View {
    let systemImage: String
    let title: String

    var body: some View {
        HStack(spacing: HLSpacing.sm) {
            Image(systemName: systemImage)
                .foregroundStyle(HLColor.textTertiary)
            Text(title)
                .font(HLFont.subheadline)
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
        }
        .padding(HLSpacing.md)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}

private struct PositionsPanel: View {
    let positions: [PerpPosition]
    let canClose: Bool
    let closingPositionCoin: String?
    let closePositionMessage: String?
    let requestClosePosition: (PerpPosition) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            Text("Positions")
                .font(HLFont.headline)
                .foregroundStyle(HLColor.textPrimary)

            if let closePositionMessage {
                Text(closePositionMessage)
                    .font(HLFont.caption)
                    .foregroundStyle(HLColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: HLSpacing.sm) {
                ForEach(positions) { position in
                    PositionRow(
                        position: position,
                        canClose: canClose,
                        isClosing: closingPositionCoin == position.coin,
                        requestClosePosition: { requestClosePosition(position) }
                    )
                }
            }
        }
        .padding(HLSpacing.md)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
    }
}

private struct PositionRow: View {
    let position: PerpPosition
    let canClose: Bool
    let isClosing: Bool
    let requestClosePosition: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: HLSpacing.xxs) {
                    HStack(spacing: HLSpacing.xs) {
                        Text(position.coin)
                            .font(HLFont.headline)
                            .foregroundStyle(HLColor.textPrimary)
                        Text(position.direction.rawValue)
                            .font(HLFont.numberCaption)
                            .foregroundStyle(directionColor)
                    }
                    Text(position.leverage?.title ?? "Leverage --")
                        .font(HLFont.numberCaption)
                        .foregroundStyle(HLColor.textTertiary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: HLSpacing.xxs) {
                    Text(currency(position.unrealizedPnl))
                        .font(HLFont.priceCell)
                        .foregroundStyle(HLColor.forChange(position.unrealizedPnl ?? 0))
                    Text(percent(position.returnOnEquity))
                        .font(HLFont.numberCaption)
                        .foregroundStyle(HLColor.textSecondary)
                }

                if canClose {
                    Button(action: requestClosePosition) {
                        if isClosing {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(HLColor.down)
                                .frame(width: 52, height: 28)
                        } else {
                            Text("平仓")
                                .font(HLFont.numberCaption)
                                .foregroundStyle(HLColor.down)
                                .frame(width: 52, height: 28)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isClosing)
                    .accessibilityLabel("Close \(position.coin) position")
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: HLSpacing.sm), count: 2), spacing: HLSpacing.xs) {
                AccountMetricTile(title: "Size", value: position.size.formatted(.number.precision(.significantDigits(2...6))))
                AccountMetricTile(title: "Value", value: currency(position.positionValue))
                AccountMetricTile(title: "Entry", value: price(position.entryPrice))
                AccountMetricTile(title: "Liq", value: price(position.liquidationPrice))
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private var directionColor: Color {
        position.direction == .long ? HLColor.up : HLColor.down
    }
}

private struct AccountMetricTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.xs) {
            Text(title)
                .font(HLFont.caption)
                .foregroundStyle(HLColor.textTertiary)
            Text(value)
                .font(HLFont.numberCaption)
                .foregroundStyle(HLColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}

private func currency(_ value: Double?) -> String {
    guard let value else { return "--" }
    return value.formatted(.currency(code: "USD").precision(.fractionLength(2)))
}

private func price(_ value: Double?) -> String {
    guard let value else { return "--" }
    return value.formatted(.number.precision(.significantDigits(2...7)))
}

private func percent(_ value: Double?) -> String {
    guard let value else { return "--" }
    return value.formatted(.percent.precision(.fractionLength(2)))
}

private func sizeText(_ value: Double?) -> String {
    guard let value else { return "--" }
    return value.formatted(.number.precision(.significantDigits(2...6)))
}

private func sideColor(_ side: OrderSide) -> Color {
    switch side {
    case .buy: return HLColor.up
    case .sell: return HLColor.down
    case .unknown: return HLColor.textSecondary
    }
}

private func orderDate(_ date: Date?) -> String {
    guard let date else { return "--" }
    return date.formatted(date: .abbreviated, time: .shortened)
}
