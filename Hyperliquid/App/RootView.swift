//
//  RootView.swift
//  Hyperliquid
//
//  Three-tab shell matching Hyperliquid mobile's core navigation:
//  markets, trade, and account. Secondary settings stays out of the tab bar.
//

import SwiftUI

struct RootView: View {
    @AppStorage("hl_environment") private var environmentRaw = HyperliquidEnvironment.mainnet.rawValue
    @State private var selectedTab = RootTab.initial
    @State private var presentedSheet: RootSheet?

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(HLColor.background)
        appearance.shadowColor = UIColor(HLColor.separator)

        let selectedAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor(HLColor.mint),
            .font: UIFont.systemFont(ofSize: 12, weight: .semibold)
        ]
        let normalAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor(HLColor.textSecondary),
            .font: UIFont.systemFont(ofSize: 12, weight: .semibold)
        ]

        appearance.stackedLayoutAppearance.selected.iconColor = UIColor(HLColor.mint)
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = selectedAttributes
        appearance.stackedLayoutAppearance.normal.iconColor = UIColor(HLColor.textSecondary)
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = normalAttributes

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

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

    static var initial: RootTab {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--initial-tab"),
              arguments.indices.contains(arguments.index(after: index))
        else { return .markets }

        switch arguments[arguments.index(after: index)] {
        case "markets":
            return .markets
        case "trade":
            return .trade
        case "portfolio", "account", "settings", "vaults":
            return .portfolio
        default:
            return .markets
        }
    }
}

private extension RootTab {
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

#Preview {
    RootView()
        .environmentObject(WalletManager())
        .preferredColorScheme(.dark)
}
