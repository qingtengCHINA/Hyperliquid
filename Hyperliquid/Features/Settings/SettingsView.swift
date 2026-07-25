//
//  SettingsView.swift
//  HyperExchange
//
//  Settings for virtual trading learning tool.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hl_environment") private var environmentRaw = HyperliquidEnvironment.mainnet.rawValue
    @AppStorage("hl_starting_balance") private var startingBalanceText = "10000"
    @AppStorage("hl_onboarding_seen") private var onboardingSeen = true
    @State private var showAbout = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HLSpacing.md) {
                    settingsHeader
                    networkSection
                    virtualAccountSection
                    learnSection
                    aboutSection
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityLabel("关闭设置")
                        .foregroundStyle(HLColor.mint)
                }
            }
        }
    }

    private var settingsHeader: some View {
        HStack(spacing: HLSpacing.md) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 5) {
                Text("HyperExchange")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text("虚拟交易学习平台")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(HLColor.textSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: HLSpacing.xs) {
                Circle()
                    .fill(HLColor.mint)
                    .frame(width: 10, height: 10)
                Text(currentEnvironment.displayName)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(HLColor.mint)
            }
        }
        .padding(HLSpacing.md)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.md).stroke(HLColor.separator, lineWidth: 1)
        }
    }

    private var networkSection: some View {
        settingsPanel(title: "数据源") {
            Picker("Environment", selection: $environmentRaw) {
                ForEach(HyperliquidEnvironment.allCases) { env in
                    Text(env.displayName).tag(env.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .tint(HLColor.mint)

            settingsFootnote("切换网络会重建行情数据源。Mainnet 数据与官方一致。")
        }
    }

    private var virtualAccountSection: some View {
        settingsPanel(title: "虚拟账户") {
            HLMetricRow(title: "说明", value: "所有交易均为模拟，不涉及真实资金。")
            HLMetricRow(title: "默认起始资金", value: "$\(startingBalanceText)")
            Button("重新查看新手引导") {
                onboardingSeen = false
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(HLColor.mint)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }


    private var learnSection: some View {
        HLSettingsSection(title: "学习") {
            Text("建议顺序：入门 → 合约 → 风险 → 实战。完成小测验后会记录进度。")
                .font(.system(size: 13))
                .foregroundStyle(HLColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var aboutSection: some View {
        settingsPanel(title: "关于") {
            HLMetricRow(title: "版本", value: appVersion)

            Link(destination: URL(string: "https://hyperliquid.gitbook.io/hyperliquid-docs")!) {
                HStack {
                    Label("Hyperliquid 数据源", systemImage: "doc.text")
                    Spacer()
                    Image(systemName: "arrow.up.right")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(HLColor.mint)
                .frame(height: 34)
            }

            settingsFootnote("HyperExchange 使用 Hyperliquid 公开 API 获取实时市场数据，仅供学习和教育目的。")
        }
    }

    private func settingsPanel<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(HLColor.textSecondary)
            VStack(spacing: HLSpacing.sm) { content() }
                .padding(HLSpacing.md)
                .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.md).stroke(HLColor.separator, lineWidth: 1)
                }
        }
    }

// settingsValueRow replaced by HLMetricRow

    private func settingsFootnote(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .regular))
            .foregroundStyle(HLColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var currentEnvironment: HyperliquidEnvironment {
        HyperliquidEnvironment(rawValue: environmentRaw) ?? .mainnet
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "-"
        return "\(v) (\(b))"
    }
}
