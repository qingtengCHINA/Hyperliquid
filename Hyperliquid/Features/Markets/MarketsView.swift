//
//  MarketsView.swift
//  Hyperliquid
//
//  High-density market selector/list modeled after Hyperliquid mobile.
//

import SwiftUI

struct MarketsView: View {
    @StateObject private var viewModel: MarketsViewModel
    private let environment: HyperliquidEnvironment

    init(environment: HyperliquidEnvironment = .mainnet) {
        self.environment = environment
        _viewModel = StateObject(
            wrappedValue: MarketsViewModel(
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
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            VStack(spacing: 0) {
                MarketSelectorHeader(viewModel: viewModel, environment: environment)
                MarketSelectorColumnHeader(sort: $viewModel.sort)
                    .padding(.horizontal, HLSpacing.md)
                ScrollView {
                    loadingRows
                }
                .scrollIndicators(.hidden)
            }
            .background(HLColor.background)

        case .loaded:
            VStack(spacing: 0) {
                MarketSelectorHeader(viewModel: viewModel, environment: environment)

                if viewModel.filteredMarkets.isEmpty {
                    HLEmptyState(systemImage: "magnifyingglass",
                                 title: "No markets",
                                 message: "Nothing matches “\(viewModel.searchText)”.")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    marketList
                }
            }
            .background(HLColor.background)

        case .failed(let message):
            VStack(spacing: 0) {
                MarketSelectorHeader(viewModel: viewModel, environment: environment)
                HLErrorState(message: message) {
                    Task { await viewModel.load() }
                }
            }
            .background(HLColor.background)
        }
    }

    private var marketList: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    ForEach(viewModel.filteredMarkets) { market in
                        NavigationLink {
                            CoinDetailView(market: market, environment: environment)
                        } label: {
                            MarketSelectorRow(
                                market: market,
                                isFavorite: viewModel.isFavorite(market),
                                toggleFavorite: { viewModel.toggleFavorite(market) }
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    MarketSelectorColumnHeader(sort: $viewModel.sort)
                }
            }
            .padding(.horizontal, HLSpacing.md)
        }
        .scrollIndicators(.hidden)
    }

    private var loadingRows: some View {
        LazyVStack(spacing: 0) {
            ForEach(0..<10, id: \.self) { _ in
                MarketSkeletonRow()
                    .padding(.horizontal, HLSpacing.md)
            }
        }
    }
}

private struct MarketSelectorHeader: View {
    @ObservedObject var viewModel: MarketsViewModel
    let environment: HyperliquidEnvironment

    var body: some View {
        VStack(spacing: 18) {
            topLine
            categoryTabs
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .background(HLColor.background)
    }

    private var topLine: some View {
        HStack(spacing: HLSpacing.sm) {
            HStack(spacing: HLSpacing.sm) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(HLColor.textSecondary)

                TextField("搜索", text: $viewModel.searchText)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.title3, design: .default, weight: .regular))
                    .foregroundStyle(HLColor.textPrimary)
                    .submitLabel(.search)
            }
            .frame(height: 56)
            .padding(.horizontal, HLSpacing.md)
            .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
            .overlay {
                RoundedRectangle(cornerRadius: HLRadius.md)
                    .stroke(HLColor.separator, lineWidth: 1)
            }

            Picker("Search Mode", selection: $viewModel.searchMode) {
                ForEach(MarketSearchMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 126, height: 56)
            .tint(HLColor.down.opacity(0.78))
        }
    }

    private var categoryTabs: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 28) {
                ForEach(MarketCategory.allCases) { category in
                    Button {
                        viewModel.selectedCategory = category
                    } label: {
                        Text(category.title)
                            .font(.system(.title3, design: .default, weight: selected(category) ? .semibold : .medium))
                            .foregroundStyle(selected(category) ? HLColor.textPrimary : HLColor.textSecondary)
                            .padding(.bottom, 10)
                            .overlay(alignment: .bottom) {
                                if selected(category) {
                                    Rectangle()
                                        .fill(HLColor.mint)
                                        .frame(height: 1)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
        .frame(height: 40)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }

    private func selected(_ category: MarketCategory) -> Bool {
        viewModel.selectedCategory == category
    }
}

private struct MarketSelectorColumnHeader: View {
    @Binding var sort: MarketSort

    var body: some View {
        HStack(alignment: .bottom) {
            Text("符号")
                .frame(maxWidth: .infinity, alignment: .leading)

            Menu {
                ForEach(MarketSort.allCases) { sortOption in
                    Button(sortOption.title) {
                        sort = sortOption
                    }
                }
            } label: {
                HStack(spacing: HLSpacing.xs) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("成交量")
                        Text("合约持仓量")
                    }
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .frame(width: 116, alignment: .trailing)
            }
            .buttonStyle(.plain)

            VStack(alignment: .trailing, spacing: 2) {
                Text("最后价格")
                Text("24小时变化")
            }
            .frame(width: 92, alignment: .trailing)
        }
        .font(HLFont.subheadline)
        .foregroundStyle(HLColor.textSecondary)
        .padding(.top, 16)
        .padding(.bottom, HLSpacing.sm)
        .background(HLColor.background)
    }
}

private struct MarketSelectorRow: View {
    let market: PerpMarket
    let isFavorite: Bool
    let toggleFavorite: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: HLSpacing.sm) {
            Button(action: toggleFavorite) {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .accessibilityLabel(isFavorite ? "Remove favorite" : "Add favorite")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(isFavorite ? Color(hex: 0xFFD166) : HLColor.textSecondary)
                    .frame(width: 28, height: 44)
            }
            .buttonStyle(.plain)

            MarketIconView(coin: market.baseSymbol, size: 34)

            VStack(alignment: .leading, spacing: HLSpacing.xs) {
                HStack(spacing: 0) {
                    Text(market.pairName)
                        .foregroundStyle(HLColor.textPrimary)
                }
                .font(.system(.title3, design: .default, weight: .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.76)

                HStack(spacing: HLSpacing.xs) {
                    Chip(text: market.kind.title)
                    if market.isPerp {
                        Chip(text: "\(market.maxLeverage)x")
                    }
                    if market.isCanonical == true {
                        Chip(text: "canonical")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 2) {
                Text(notionalText(market.dayVolume))
                    .font(.system(.title3, design: .monospaced, weight: .medium))
                    .foregroundStyle(HLColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(notionalText(market.openInterest))
                    .font(HLFont.priceCell)
                    .foregroundStyle(HLColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(width: 112, alignment: .trailing)

            VStack(alignment: .trailing, spacing: 2) {
                Text(priceText)
                    .font(.system(.title3, design: .monospaced, weight: .medium))
                    .foregroundStyle(HLColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .contentTransition(.numericText())
                Text(changeText)
                    .font(HLFont.priceCell)
                    .foregroundStyle(HLColor.forChange(market.dayChangeFraction ?? 0))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .contentTransition(.numericText())
            }
            .frame(width: 88, alignment: .trailing)
        }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(market.pairName), price \(priceText), \(changeText)")
    }

    private var priceText: String {
        guard let price = market.markPrice else { return "--" }
        return price.formatted(.number.precision(.significantDigits(2...7)))
    }

    private var changeText: String {
        guard let change = market.dayChangeFraction else { return "--" }
        return change.formatted(.percent.sign(strategy: .always()).precision(.fractionLength(2)))
    }

    private func notionalText(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.currency(code: "USD").notation(.compactName).precision(.fractionLength(2)))
    }
}

private struct Chip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(HLFont.numberCaption)
            .foregroundStyle(HLColor.mint)
            .padding(.horizontal, HLSpacing.xs)
            .padding(.vertical, 2)
            .background(Color(hex: 0x113D34), in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct MarketSkeletonRow: View {
    var body: some View {
        HStack(alignment: .center, spacing: HLSpacing.sm) {
            RoundedRectangle(cornerRadius: 5)
                .frame(width: 28, height: 28)
            Circle()
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: HLSpacing.xs) {
                RoundedRectangle(cornerRadius: 4).frame(width: 104, height: 18)
                HStack(spacing: HLSpacing.xs) {
                    RoundedRectangle(cornerRadius: 4).frame(width: 38, height: 16)
                    RoundedRectangle(cornerRadius: 4).frame(width: 30, height: 16)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                RoundedRectangle(cornerRadius: 4).frame(width: 82, height: 18)
                RoundedRectangle(cornerRadius: 4).frame(width: 64, height: 12)
            }
            .frame(width: 112, alignment: .trailing)
            VStack(alignment: .trailing, spacing: 6) {
                RoundedRectangle(cornerRadius: 4).frame(width: 68, height: 18)
                RoundedRectangle(cornerRadius: 4).frame(width: 58, height: 12)
            }
            .frame(width: 88, alignment: .trailing)
        }
        .foregroundStyle(HLColor.surfaceElevated)
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HLColor.separator)
                .frame(height: 1)
        }
    }
}
