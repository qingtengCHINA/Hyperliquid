//
//  InteractiveDemos.swift
//  HyperExchange
//
//  Inline interactive demos for lessons — sliders, calculators, etc.
//

import SwiftUI

// MARK: - Leverage Slider Demo

struct LeverageSliderDemo: View {
    @State private var leverage: Double = 5
    let notional: Double = 10_000
    let priceMove: Double = 0.01 // 1%

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            Text("杠杆倍数: \(Int(leverage))x")
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundStyle(leverageColor)

            Slider(value: $leverage, in: 1...50, step: 1)
                .tint(HLColor.mint)

            HStack(spacing: HLSpacing.md) {
                demoMetric(title: "保证金", value: "$\(Int(notional / leverage))")
                demoMetric(title: "价格波动 1%", value: pnlText)
                demoMetric(title: "保证金变化", value: marginPctText)
            }

            if leverage >= 20 {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(HLColor.warning)
                    Text("高杠杆！价格反向波动 \(String(format: "%.1f", 100 / leverage))% 即触发强平。")
                        .font(.system(size: 12))
                        .foregroundStyle(HLColor.warning)
                }
            }
        }
    }

    private var leverageColor: Color {
        if leverage <= 5 { return HLColor.mint }
        if leverage <= 20 { return HLColor.warning }
        return HLColor.down
    }

    private var pnlText: String {
        let pnl = notional * priceMove * leverage
        return "+/- $\(String(format: "%.0f", pnl))"
    }

    private var marginPctText: String {
        let pct = priceMove * leverage * 100
        return "\(String(format: "%.1f", pct))%"
    }

    private func demoMetric(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(HLColor.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}

// MARK: - Risk/Reward Calculator Demo

struct RiskRewardDemo: View {
    @State private var entryText: String = "65000"
    @State private var stopLossText: String = "63000"
    @State private var takeProfitText: String = "70000"

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            demoInputRow(label: "入场价", text: $entryText)
            demoInputRow(label: "止损价", text: $stopLossText)
            demoInputRow(label: "止盈价", text: $takeProfitText)

            Divider().background(HLColor.separator)

            if let entry = Double(entryText),
               let sl = Double(stopLossText),
               let tp = Double(takeProfitText),
               entry > 0 {
                let risk = abs(entry - sl)
                let reward = abs(tp - entry)
                let ratio = risk > 0 ? reward / risk : 0

                HStack(spacing: HLSpacing.md) {
                    demoMetric(title: "风险", value: "$\(Int(risk))")
                    demoMetric(title: "收益", value: "$\(Int(reward))")
                    demoMetric(title: "R/R 比", value: "1:\(String(format: "%.1f", ratio))", color: ratio >= 2 ? HLColor.up : ratio >= 1 ? HLColor.warning : HLColor.down)
                }

                if ratio >= 2 {
                    Label("优秀的风险收益比！", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(HLColor.up)
                } else if ratio < 1 {
                    Label("风险大于收益，建议调整。", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(HLColor.warning)
                }
            } else {
                Text("输入有效价格查看风险收益比")
                    .font(.system(size: 13))
                    .foregroundStyle(HLColor.textTertiary)
            }
        }
    }

    private func demoInputRow(label: String, text: Binding<String>) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 16, weight: .medium, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .frame(width: 120)
        }
        .frame(height: 36)
        .padding(.horizontal, HLSpacing.sm)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private func demoMetric(title: String, value: String, color: Color = HLColor.textPrimary) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(HLColor.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}
