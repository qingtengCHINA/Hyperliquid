//
//  MarketIconView.swift
//  Hyperliquid
//
//  Network-backed market icon with a ticker fallback. Crypto icons are loaded
//  from the open-source cryptocurrency-icons repository when a matching symbol
//  exists; synthetic stocks and unsupported assets fall back to text.
//

import SwiftUI

struct MarketIconView: View {
    let coin: String
    var size: CGFloat = 34

    var body: some View {
        AsyncImage(url: iconURL) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFit()
                    .clipShape(Circle())
                    .background(Circle().fill(HLColor.surfaceElevated))
            case .empty:
                fallback
                    .overlay {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(HLColor.textSecondary)
                    }
            case .failure:
                fallback
            @unknown default:
                fallback
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("\(coin) icon")
    }

    private var iconURL: URL? {
        guard let symbol = normalizedCryptoSymbol else { return nil }
        return URL(string: "https://raw.githubusercontent.com/spothq/cryptocurrency-icons/master/128/color/\(symbol).png")
    }

    private var normalizedCryptoSymbol: String? {
        let upper = coin
            .uppercased()
            .split(separator: "/")
            .first
            .map(String.init) ?? coin.uppercased()
        guard !upper.hasPrefix("@") else { return nil }
        let aliases: [String: String] = [
            "UBTC": "BTC",
            "UETH": "ETH",
            "KPEPE": "PEPE",
            "KFLOKI": "FLOKI",
            "KBONK": "BONK",
            "KSHIB": "SHIB",
            "KNEIRO": "NEIRO"
        ]
        let mapped = aliases[upper] ?? upper
        guard mapped.range(of: #"^[A-Z0-9]{2,12}$"#, options: .regularExpression) != nil else {
            return nil
        }
        return mapped.lowercased()
    }

    private var fallback: some View {
        ZStack {
            Circle()
                .fill(HLColor.surfaceElevated)
            Circle()
                .stroke(HLColor.separator, lineWidth: 1)
            Text(fallbackText)
                .font(.system(size: max(11, size * 0.34), weight: .semibold, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private var fallbackText: String {
        let symbol = coin.split(separator: "/").first.map(String.init) ?? coin
        return String(symbol.prefix(symbol.count <= 3 ? 2 : 1)).uppercased()
    }
}
