//
//  HLTypography.swift
//  Hyperliquid
//
//  Type tokens. All numeric/price/size content uses a monospaced-digit
//  face so columns of figures align — standard for trading UIs.
//  Everything scales with Dynamic Type via relativeTo:.
//

import SwiftUI

enum HLFont {
    // Display / headlines
    static let largeTitle = Font.system(.largeTitle, design: .default, weight: .bold)
    static let title = Font.system(.title2, design: .default, weight: .semibold)
    static let headline = Font.system(.headline, design: .default, weight: .semibold)
    static let body = Font.system(.body)
    static let subheadline = Font.system(.subheadline)
    static let caption = Font.system(.caption)

    // Numeric — monospaced digits for aligned price/size columns.
    static func mono(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .monospaced, weight: weight)
    }

    static let priceLarge = Font.system(.title, design: .monospaced, weight: .semibold)
    static let priceCell = Font.system(.subheadline, design: .monospaced, weight: .regular)
    static let numberCaption = Font.system(.caption, design: .monospaced, weight: .regular)
}
