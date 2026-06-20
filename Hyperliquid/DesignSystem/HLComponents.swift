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
