//
//  HLStateView.swift
//  Hyperliquid
//
//  Reusable loading / empty / error states so every screen handles the full
//  data lifecycle instead of only the happy path.
//

import SwiftUI

/// Generic async loading phase for a value of type `T`.
enum LoadPhase<T> {
    case idle
    case loading
    case loaded(T)
    case failed(String)
}

/// Skeleton row used while content loads (no spinners — matches list shape).
struct HLSkeletonRow: View {
    @State private var shimmer = false

    var body: some View {
        HStack(spacing: HLSpacing.md) {
            RoundedRectangle(cornerRadius: HLRadius.sm)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: HLSpacing.xs) {
                RoundedRectangle(cornerRadius: 4).frame(width: 90, height: 12)
                RoundedRectangle(cornerRadius: 4).frame(width: 60, height: 10)
            }
            Spacer()
            RoundedRectangle(cornerRadius: 4).frame(width: 70, height: 12)
        }
        .foregroundStyle(HLColor.surfaceElevated)
        .opacity(shimmer ? 0.45 : 0.9)
        .padding(.vertical, HLSpacing.sm)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                shimmer = true
            }
        }
    }
}

/// Centered empty state with optional action.
struct HLEmptyState: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: HLSpacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(HLColor.textTertiary)
            VStack(spacing: HLSpacing.xs) {
                Text(title)
                    .font(HLFont.headline)
                    .foregroundStyle(HLColor.textPrimary)
                Text(message)
                    .font(HLFont.subheadline)
                    .foregroundStyle(HLColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(HLColor.mint)
                    .foregroundStyle(HLColor.background)
            }
        }
        .padding(HLSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Inline error state with retry.
struct HLErrorState: View {
    let message: String
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: HLSpacing.md) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 36))
                .foregroundStyle(HLColor.warning)
            Text(message)
                .font(HLFont.subheadline)
                .foregroundStyle(HLColor.textSecondary)
                .multilineTextAlignment(.center)
            if let retry {
                Button("Retry", action: retry)
                    .buttonStyle(.bordered)
                    .tint(HLColor.mint)
            }
        }
        .padding(HLSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
