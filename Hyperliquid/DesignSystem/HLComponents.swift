//
//  HLComponents.swift
//  HyperExchange
//
//  Reusable design-system components to replace scattered hand-rolled UI.
//

import SwiftUI

// MARK: - Panel (card surface with border)

struct HLPanel<Content: View>: View {
    let radius: CGFloat
    let content: () -> Content

    init(radius: CGFloat = HLRadius.md, @ViewBuilder content: @escaping () -> Content) {
        self.radius = radius
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(HLColor.surface, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius).stroke(HLColor.separator, lineWidth: 1)
            }
    }
}

struct HLElevatedPanel<Content: View>: View {
    let radius: CGFloat
    let content: () -> Content

    init(radius: CGFloat = HLRadius.sm, @ViewBuilder content: @escaping () -> Content) {
        self.radius = radius
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius).stroke(HLColor.separator, lineWidth: 1)
            }
    }
}

// MARK: - Separator

struct HLSeparator: View {
    var body: some View {
        Rectangle().fill(HLColor.separator).frame(height: 1)
    }
}

// MARK: - Chrome button (top-bar icon button)

struct HLChromeButton: View {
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
                    RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.separator, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Action button (settings-style)

struct HLActionButton: View {
    let title: String
    let systemImage: String
    var isPrimary = false
    var isDestructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .foregroundStyle(foreground)
                .background(bg, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm).stroke(stroke, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }

    private var foreground: Color {
        if isPrimary { return HLColor.background }
        if isDestructive { return HLColor.down }
        return HLColor.textPrimary
    }
    private var bg: Color { isPrimary ? HLColor.mint : HLColor.surfaceElevated }
    private var stroke: Color { isDestructive ? HLColor.down.opacity(0.35) : HLColor.separator }
}

// MARK: - Metric row (label on left, value on right)

struct HLMetricRow: View {
    let title: String
    let value: String
    var valueColor: Color = HLColor.textPrimary

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
        }
    }
}

// MARK: - Stat line (larger metric row for overview panels)

struct HLStatLine: View {
    let title: String
    let value: String
    var valueColor: Color = HLColor.textPrimary

    var body: some View {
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
                .contentTransition(.numericText())
        }
    }
}

// MARK: - Dense input row (trade ticket style)

struct HLDenseInput: View {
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
            RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.separator, lineWidth: 1)
        }
    }
}

// MARK: - Skeleton row

struct HLSkeleton: View {
    var width: CGFloat? = nil
    var height: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(HLColor.surfaceElevated)
            .frame(width: width, height: height)
    }
}
// MARK: - Top Chrome (shared across all screens)

struct HLTopChrome<Trailing: View>: View {
    @Environment(\.appChromeActions) private var chromeActions
    let environment: HyperliquidEnvironment
    @ViewBuilder var trailing: () -> Trailing

    init(environment: HyperliquidEnvironment, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.environment = environment
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 12) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .accessibilityLabel("HyperExchange")

            Spacer()

            trailing()

            HLChromeButton(systemImage: "gearshape", action: chromeActions.openSettings)
        }
        .padding(.horizontal, HLSpacing.md)
        .padding(.vertical, 10)
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            HLSeparator()
        }
    }
}

// MARK: - Tab bar (inline, used in Portfolio and CoinDetail)

struct HLInlineTabBar<Tab: Hashable & CaseIterable & Identifiable>: View where Tab.AllCases: RandomAccessCollection, Tab.ID == Tab {
    @Binding var selection: Tab
    let title: (Tab) -> String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(Tab.allCases)) { tab in
                Button { selection = tab } label: {
                    Text(title(tab))
                        .font(.system(size: 16, weight: selection == tab ? .semibold : .regular))
                        .foregroundStyle(selection == tab ? HLColor.textPrimary : HLColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .overlay(alignment: .bottom) {
                            if selection == tab {
                                Rectangle().fill(HLColor.mint).frame(height: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .background(HLColor.background)
        .overlay(alignment: .bottom) {
            HLSeparator()
        }
    }
}

// MARK: - Metric tile (used in Portfolio grid)

struct HLMetricTile: View {
    let title: String
    let value: String

    var body: some View {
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
}

// MARK: - Settings section panel

struct HLSettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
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
}

// MARK: - Settings footnote

struct HLSettingsFootnote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .regular))
            .foregroundStyle(HLColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Toggle row (checkbox-style toggle)

struct HLToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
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

// MARK: - Side selector (buy/sell toggle)

struct HLSideSelector: View {
    @Binding var side: OrderTicketSide

    var body: some View {
        HStack(spacing: 0) {
            sideButton(title: "买入 / 做多", isSelected: side == .buy, color: HLColor.mint) {
                side = .buy
            }
            sideButton(title: "卖出 / 做空", isSelected: side == .sell, color: HLColor.down) {
                side = .sell
            }
        }
        .frame(height: 44)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }

    private func sideButton(title: String, isSelected: Bool, color: Color, action: @escaping () -> Void) -> some View {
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

// MARK: - Primary action button (submit style)

struct HLPrimaryButton: View {
    let title: String
    let color: Color
    var isLoading: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                if isLoading {
                    ProgressView().tint(HLColor.background)
                }
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(HLColor.background)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(color.opacity(isDisabled ? 0.38 : 1), in: RoundedRectangle(cornerRadius: HLRadius.sm))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}
