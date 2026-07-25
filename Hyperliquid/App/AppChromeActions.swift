//
//  AppChromeActions.swift
//  Hyperliquid
//
//  Root-owned actions exposed to feature-level top chrome. This keeps
//  secondary surfaces out of the bottom tab bar without orphaning them.
//

import SwiftUI

struct AppChromeActions {
    var openSettings: () -> Void = {}
    var selectTab: (RootTab) -> Void = { _ in }
}

private struct AppChromeActionsKey: EnvironmentKey {
    static let defaultValue = AppChromeActions()
}

extension EnvironmentValues {
    var appChromeActions: AppChromeActions {
        get { self[AppChromeActionsKey.self] }
        set { self[AppChromeActionsKey.self] = newValue }
    }
}

struct NetworkStatusMenu: View {
    @AppStorage("hl_environment") private var environmentRaw = HyperliquidEnvironment.mainnet.rawValue
    let environment: HyperliquidEnvironment
    let walletState: WalletManager.State
    var width: CGFloat = 138

    var body: some View {
        Group {
            if walletState == .locked {
                HStack(spacing: HLSpacing.sm) {
                    Text(statusText)
                        .font(HLFont.priceCell)
                        .foregroundStyle(HLColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HLColor.mint)
                }
            } else {
                Menu {
                    ForEach(HyperliquidEnvironment.allCases) { option in
                        Button {
                            environmentRaw = option.rawValue
                        } label: {
                            Label(option.displayName, systemImage: environment == option ? "checkmark.circle.fill" : "circle")
                        }
                    }
                } label: {
                    HStack(spacing: HLSpacing.sm) {
                        Text(statusText)
                            .font(HLFont.priceCell)
                            .foregroundStyle(HLColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(HLColor.textSecondary)
                    }
                }
            }
        }
        .frame(width: width, height: 44)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.sm)
                .stroke(HLColor.separator, lineWidth: 1)
        }
        .accessibilityLabel("Network")
        .accessibilityValue(statusText)
    }

    private var statusText: String {
        switch walletState {
        case .locked:
            return "\(environment.displayName) · 演示"
        case .readOnly(let address), .agentReady(let address):
            return shortAddress(address)
        }
    }

    private func shortAddress(_ address: String) -> String {
        guard address.count > 12 else { return address }
        return "\(address.prefix(6))...\(address.suffix(4))"
    }
}
