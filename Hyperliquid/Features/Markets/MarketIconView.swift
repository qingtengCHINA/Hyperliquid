//
//  MarketIconView.swift
//  Hyperliquid
//
//  Multi-source market icon loader with 3-source cascade for maximum
//  coverage across all 537+ Hyperliquid trading pairs.
//

import SwiftUI

struct MarketIconView: View {
    let coin: String
    var size: CGFloat = 34

    var body: some View {
        MultiSourceIconView(
            urls: IconURLBuilder.urls(for: coin),
            fallback: coloredAvatar,
            size: size
        )
    }

    private var coloredAvatar: some View {
        let resolved = IconURLBuilder.resolvedSymbol(for: coin)
        return ZStack {
            Circle()
                .fill(avatarColor(resolved).opacity(0.18))
            Circle()
                .stroke(avatarColor(resolved).opacity(0.4), lineWidth: 1)
            Text(avatarText(resolved))
                .font(.system(size: max(11, size * 0.36), weight: .bold, design: .rounded))
                .foregroundStyle(avatarColor(resolved))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(width: size, height: size)
    }

    private func avatarText(_ symbol: String) -> String {
        let s = symbol.hasPrefix("@") ? String(symbol.dropFirst()) : symbol
        return s.count <= 3 ? s : String(s.prefix(2))
    }

    private func avatarColor(_ symbol: String) -> Color {
        let hash = abs(symbol.hashValue)
        let hue = Double(hash % 360) / 360.0
        return Color(hue: hue, saturation: 0.65, brightness: 0.85)
    }
}

// MARK: - URL builder (pure, testable)

enum IconURLBuilder {
    // Comprehensive alias map for Hyperliquid wrapped/prefixed tokens
    private static let aliases: [String: String] = [
        // Wrapped / bridged
        "UBTC": "BTC", "UETH": "ETH", "USOL": "SOL", "UAVAX": "AVAX",
        "UXPL": "XPL", "UWLD": "WLD", "UENA": "ENA", "UDOGE": "DOGE",
        "UZEC": "ZEC", "UMON": "MON", "UMOG": "MOG", "UMEGA": "MEGA",
        // K-prefixed (KuCoin/HL)
        "KPEPE": "PEPE", "KFLOKI": "FLOKI", "KBONK": "BONK",
        "KSHIB": "SHIB", "KNEIRO": "NEIRO", "KLUNC": "LUNC",
        "KDOGS": "DOGS", "KAITO": "KAITO",
        // H-prefixed (Hyperliquid-native wrappers)
        "HYPE": "HYPE", "HYPER": "HYPER",
        "HBAR": "HBAR", "HBNB": "BNB",
        "HPENGU": "PENGU", "HTAO": "TAO",
        "HSEI": "SEI",
        // Index-wrapped spot tokens
        "UBONK": "BONK", "UFART": "FART",
        // FI-wrapped
        "FXRP": "XRP", "WXRP": "XRP",
        // Ticker variants
        "BNB0": "BNB", "BNB1": "BNB",
        "XRP1": "XRP", "IXRP": "XRP",
        "LINK0": "LINK", "TRX0": "TRX", "TRX1": "TRX",
        "AAVE0": "AAVE", "AVAX0": "AVAX",
        "CFX0": "CFX", "PEPE0": "PEPE", "TAO1": "TAO",
        "XMR1": "XMR", "IZEC": "ZEC", "BZEC": "ZEC",
        // TradFi proxies
        "UUUSPX": "SPY",
    ]

    // TradFi symbols get a special system-icon approach
    private static let tradFiSymbols: Set<String> = [
        "AAPL", "AMZN", "COIN", "DIA", "EUR", "GLD", "GOOGL", "IBIT", "JPY",
        "META", "MSTR", "MSFT", "NVDA", "PAXG", "QQQ", "SLV", "SPY", "TSLA",
        "USO", "VIX", "RUB", "TSLA", "CRCL", "HOOD", "OPENAI", "SPACEX",
        "ORCL", "AVGO", "MU", "QQQM", "NQ", "SPCX", "SPCXD",
    ]

    /// Resolve the raw coin name to a clean symbol for icon lookup.
    static func resolvedSymbol(for coin: String) -> String {
        let upper = coin
            .uppercased()
            .split(separator: "/")
            .first
            .map(String.init) ?? coin.uppercased()
        return aliases[upper] ?? upper
    }

    /// Build an ordered list of icon URLs to try (best sources first).
    static func urls(for coin: String) -> [URL] {
        let sym = resolvedSymbol(for: coin).lowercased()
        guard !sym.isEmpty, !tradFiSymbols.contains(sym.uppercased()) else { return [] }

        var urls: [URL] = []

        // Source 1: CoinCap (fast, broad coverage for established tokens)
        if let u = URL(string: "https://assets.coincap.io/assets/icons/\(sym)@2x.png") {
            urls.append(u)
        }

        // Source 2: ErikThiart GitHub (covers many HL-native & meme tokens)
        if let u = URL(string: "https://raw.githubusercontent.com/ErikThiart/cryptocurrency-icons/master/128/\(sym).png") {
            urls.append(u)
        }

        // Source 3: spothq via jsDelivr CDN (classic fallback, fast)
        if let u = URL(string: "https://cdn.jsdelivr.net/gh/spothq/cryptocurrency-icons@master/128/color/\(sym).png") {
            urls.append(u)
        }

        return urls
    }
}

// MARK: - Multi-source async image loader

private struct MultiSourceIconView: View {
    let urls: [URL]
    let fallback: AnyView
    let size: CGFloat

    init(urls: [URL], fallback: some View, size: CGFloat) {
        self.urls = urls
        self.fallback = AnyView(fallback)
        self.size = size
    }

    var body: some View {
        MultiSourceIconInner(urls: urls, fallback: fallback, size: size)
    }
}

private struct MultiSourceIconInner: View {
    let urls: [URL]
    let fallback: AnyView
    let size: CGFloat
    @State private var activeIndex = 0

    var body: some View {
        if activeIndex < urls.count {
            AsyncImage(url: urls[activeIndex]) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                        .clipShape(Circle())
                        .background(Circle().fill(HLColor.surfaceElevated))
                case .failure:
                    Color.clear
                        .onAppear {
                            if activeIndex < urls.count - 1 {
                                activeIndex += 1
                            } else {
                                activeIndex = urls.count
                            }
                        }
                case .empty:
                    ZStack {
                        Circle()
                            .fill(HLColor.surfaceElevated)
                        ProgressView()
                            .controlSize(.mini)
                            .tint(HLColor.textTertiary)
                    }
                @unknown default:
                    fallback
                }
            }
            .frame(width: size, height: size)
            .id(activeIndex)
        } else {
            fallback
                .frame(width: size, height: size)
        }
    }
}
