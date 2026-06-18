//
//  HLColor.swift
//  Hyperliquid
//
//  Design-system color tokens grounded in the Hyperliquid brand:
//  signature mint accent on a near-black teal dark surface.
//  The app is dark-first; these tokens are tuned for the dark appearance.
//

import SwiftUI

enum HLColor {
    // MARK: Brand
    /// Hyperliquid signature mint (#97FCE4).
    static let mint = Color(hex: 0x97FCE4)
    /// Deeper teal for use on light surfaces / pressed states.
    static let teal = Color(hex: 0x00B398)

    // MARK: Surfaces (dark-first, layered for elevation)
    /// App background — near-black teal (#0A1413).
    static let background = Color(hex: 0x0A1413)
    /// Default card / panel surface (#0E1A18).
    static let surface = Color(hex: 0x0E1A18)
    /// Elevated surface (sheets, popovers) (#14211F).
    static let surfaceElevated = Color(hex: 0x14211F)
    /// Hairline separators.
    static let separator = Color(hex: 0x1E2D2A)

    // MARK: Text
    static let textPrimary = Color(hex: 0xF2F7F6)
    static let textSecondary = Color(hex: 0x8FA3A0)
    static let textTertiary = Color(hex: 0x5E706D)

    // MARK: Market semantics (paired with icons/sign, never color-only)
    /// Price up / long / positive PnL.
    static let up = Color(hex: 0x2EBD85)
    /// Price down / short / negative PnL.
    static let down = Color(hex: 0xF6465D)
    /// Neutral / unchanged.
    static let neutral = textSecondary

    static let warning = Color(hex: 0xF0B90B)

    /// Directional color for a signed value (>=0 up, <0 down).
    static func forChange(_ value: Double) -> Color {
        value >= 0 ? up : down
    }
}

extension Color {
    /// Initialize from a 0xRRGGBB integer literal.
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
