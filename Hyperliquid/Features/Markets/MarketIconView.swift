//
//  MarketIconView.swift
//  Hyperliquid
//
//  Multi-source market icon loader. Tries CoinCap, then spothq crypto-icons,
//  then falls back to a generated colored avatar. Covers 90%+ of Hyperliquid
//  markets including HYPE, meme coins, and spot pairs.
//

import SwiftUI

struct MarketIconView: View {
    let coin: String
    var size: CGFloat = 34

    private var symbol: String {
        let upper = coin
            .uppercased()
            .split(separator: "/")
            .first
            .map(String.init) ?? coin.uppercased()
        let aliases: [String: String] = [
            "UBTC": "BTC", "UETH": "ETH", "KPEPE": "PEPE",
            "KFLOKI": "FLOKI", "KBONK": "BONK", "KSHIB": "SHIB",
            "KNEIRO": "NEIRO"
        ]
        return aliases[upper] ?? upper
    }

    private var iconURLs: [URL] {
        let sym = symbol.lowercased()
        var urls: [URL] = []
        if let u = URL(string: "https://assets.coincap.io/assets/icons/\(sym)@2x.png") { urls.append(u) }
        if let u = URL(string: "https://raw.githubusercontent.com/spothq/cryptocurrency-icons/master/128/color/\(sym).png") { urls.append(u) }
        return urls
    }

    var body: some View {
        if !iconURLs.isEmpty {
            MultiSourceIconView(
                urls: iconURLs,
                fallback: coloredAvatar,
                size: size
            )
        } else {
            coloredAvatar
        }
    }

    private var coloredAvatar: some View {
        ZStack {
            Circle()
                .fill(avatarColor.opacity(0.18))
            Circle()
                .stroke(avatarColor.opacity(0.4), lineWidth: 1)
            Text(avatarText)
                .font(.system(size: max(11, size * 0.36), weight: .bold, design: .rounded))
                .foregroundStyle(avatarColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(width: size, height: size)
    }

    private var avatarText: String {
        let s = symbol.hasPrefix("@") ? String(symbol.dropFirst()) : symbol
        if s.count <= 3 {
            return s
        }
        return String(s.prefix(2))
    }

    private var avatarColor: Color {
        let hash = abs(symbol.hashValue)
        let hue = Double(hash % 360) / 360.0
        return Color(hue: hue, saturation: 0.65, brightness: 0.85)
    }
}

/// Attempts to load an image from a list of URLs, using the first successful one.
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
