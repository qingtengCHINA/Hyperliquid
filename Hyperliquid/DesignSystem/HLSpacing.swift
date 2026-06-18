//
//  HLSpacing.swift
//  Hyperliquid
//
//  8pt spacing grid + shared radii. Use these instead of magic numbers
//  so layout stays consistent across screens.
//

import CoreGraphics

enum HLSpacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48

    /// Minimum tappable target per Apple HIG.
    static let minTouchTarget: CGFloat = 44
}

enum HLRadius {
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let pill: CGFloat = 999
}
