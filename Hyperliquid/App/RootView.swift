//
//  RootView.swift
//  HyperExchange
//
//  Three-tab shell: markets, trade, and portfolio.
//

import SwiftUI

struct RootView: View {
    @AppStorage("hl_environment") private var environmentRaw = HyperliquidEnvironment.mainnet.rawValue
    @State private var selectedTab = RootTab.markets
    @State private var presentedSheet: RootSheet?

    var body: some View {
        TabView(selection: $selectedTab) {
            MarketsView(environment: environment)
                .id("markets-\(environment.rawValue)")
                .tabItem { Label(RootTab.markets.title, systemImage: RootTab.markets.systemImage) }
                .tag(RootTab.markets)

            TradeView(environment: environment)
                .id("trade-\(environment.rawValue)")
                .tabItem { Label(RootTab.trade.title, systemImage: RootTab.trade.systemImage) }
                .tag(RootTab.trade)

            PortfolioView(environment: environment)
                .id("portfolio-\(environment.rawValue)")
                .tabItem { Label(RootTab.portfolio.title, systemImage: RootTab.portfolio.systemImage) }
                .tag(RootTab.portfolio)
        }
        .background(HLColor.background)
        .environment(\.appChromeActions, AppChromeActions(
            openSettings: { presentedSheet = .settings }
        ))
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .settings:
                SettingsView()
            }
        }
        .tint(HLColor.mint)
    }

    private var environment: HyperliquidEnvironment {
        HyperliquidEnvironment(rawValue: environmentRaw) ?? .mainnet
    }
}

private enum RootSheet: String, Identifiable {
    case settings
    var id: String { rawValue }
}

private enum RootTab: String, CaseIterable, Identifiable {
    case markets
    case trade
    case portfolio

    var id: String { rawValue }
    var title: String {
        switch self {
        case .markets: return "市场"
        case .trade: return "交易"
        case .portfolio: return "账户"
        }
    }
    var systemImage: String {
        switch self {
        case .markets: return "chart.bar.fill"
        case .trade: return "arrow.left.arrow.right"
        case .portfolio: return "person.crop.circle.fill"
        }
    }
}
