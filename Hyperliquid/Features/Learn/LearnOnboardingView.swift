//
//  LearnOnboardingView.swift
//  HyperExchange
//

import SwiftUI

struct LearnOnboardingView: View {
    @Environment(\.appChromeActions) private var chromeActions
    let onFinish: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HLSpacing.md) {
                    VStack(alignment: .leading, spacing: HLSpacing.sm) {
                        Text("欢迎来到 HyperExchange")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(HLColor.textPrimary)
                        Text("这是一个零成本虚拟交易学习 App。行情来自 Hyperliquid，资金全部模拟，适合初学者和孩子练习。")
                            .font(.system(size: 15))
                            .foregroundStyle(HLColor.textSecondary)
                    }

                    onboardingCard(title: "1. 先看市场", body: "在「市场」页观察真实价格、K 线与成交。", tab: .markets)
                    onboardingCard(title: "2. 学基础概念", body: "在「学习」页按顺序了解合约、做多做空、保证金和强平。", tab: .learn)
                    onboardingCard(title: "3. 虚拟下单", body: "在「交易」页用虚拟余额练习下单，不涉及真实钱包。", tab: .trade)
                    onboardingCard(title: "4. 复盘盈亏", body: "在「账户」页查看持仓、历史成交、胜率和盈亏。", tab: .portfolio)

                    HLPrimaryButton(title: "开始学习", color: HLColor.mint) {
                        chromeActions.selectTab(.learn)
                        onFinish()
                    }
                }
                .padding(HLSpacing.md)
            }
            .background(HLColor.background)
            .navigationTitle("新手引导")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("跳过") { onFinish() }
                        .foregroundStyle(HLColor.mint)
                }
            }
        }
    }

    private func onboardingCard(title: String, body: String, tab: RootTab) -> some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text(body)
                    .font(.system(size: 14))
                    .foregroundStyle(HLColor.textSecondary)
                Button("去看看") {
                    chromeActions.selectTab(tab)
                    onFinish()
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(HLColor.mint)
            }
            .padding(HLSpacing.md)
        }
    }
}
