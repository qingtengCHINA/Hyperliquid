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
    @State private var showOnboarding = false
    @AppStorage("hl_onboarding_seen") private var onboardingSeen = false
    @EnvironmentObject private var engine: VirtualTradingEngine
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @EnvironmentObject private var badgeStore: BadgeStore
    @State private var toastBadge: Badge?
    @State private var showToast = false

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

            LearnView()
                .tabItem { Label(RootTab.learn.title, systemImage: RootTab.learn.systemImage) }
                .tag(RootTab.learn)
        }
        .background(HLColor.background)
        .environment(\.appChromeActions, AppChromeActions(
            openSettings: { presentedSheet = .settings },
            selectTab: { selectedTab = $0 }
        ))
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .settings:
                SettingsView()
            }
        }
        .sheet(isPresented: $showOnboarding) {
            LearnOnboardingView {
                onboardingSeen = true
                showOnboarding = false
            }
        }
        .tint(HLColor.mint)
        .onAppear {
            taskStore.bindEngine(engine)
            if !onboardingSeen {
                showOnboarding = true
            }
        }
        .onChange(of: onboardingSeen) { _, seen in
            if !seen {
                showOnboarding = true
            }
        }
        .onChange(of: badgeStore.hasNewUnlocks) { _, hasNew in
            if hasNew, let badgeID = badgeStore.newUnlocks.first,
               let badge = BadgeContent.badge(id: badgeID) {
                toastBadge = badge
                showToast = true
                // Auto-dismiss after 3 seconds
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    showToast = false
                    try? await Task.sleep(for: .milliseconds(300))
                    badgeStore.clearNewUnlocks()
                    toastBadge = nil
                }
            }
        }
        .overlay(alignment: .top) {
            if showToast, let badge = toastBadge {
                BadgeUnlockToast(badge: badge)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .padding(.top, 8)
                    .onTapGesture {
                        showToast = false
                        badgeStore.clearNewUnlocks()
                        toastBadge = nil
                        selectedTab = .learn
                    }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showToast)
    }

    private var environment: HyperliquidEnvironment {
        HyperliquidEnvironment(rawValue: environmentRaw) ?? .mainnet
    }
}

private enum RootSheet: String, Identifiable {
    case settings
    var id: String { rawValue }
}

enum RootTab: String, CaseIterable, Identifiable {
    case markets
    case trade
    case portfolio
    case learn

    var id: String { rawValue }
    var title: String {
        switch self {
        case .markets: return "市场"
        case .trade: return "交易"
        case .portfolio: return "账户"
        case .learn: return "学习"
        }
    }
    var systemImage: String {
        switch self {
        case .markets: return "chart.bar.fill"
        case .trade: return "arrow.left.arrow.right"
        case .portfolio: return "person.crop.circle.fill"
        case .learn: return "graduationcap.fill"
        }
    }
}

// MARK: - Badge unlock toast

struct BadgeUnlockToast: View {
    let badge: Badge

    var body: some View {
        HStack(spacing: HLSpacing.sm) {
            ZStack {
                Circle()
                    .fill(Color(hex: badge.colorHex).opacity(0.25))
                    .frame(width: 40, height: 40)
                Image(systemName: badge.systemImage)
                    .font(.system(size: 18))
                    .foregroundStyle(Color(hex: badge.colorHex))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("🎉 新徽章解锁！")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(HLColor.mint)
                Text(badge.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(HLColor.textTertiary)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.vertical, 12)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.md))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.md)
                .stroke(Color(hex: badge.colorHex).opacity(0.4), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.3), radius: 12, y: 4)
        .padding(.horizontal, HLSpacing.md)
    }
}
