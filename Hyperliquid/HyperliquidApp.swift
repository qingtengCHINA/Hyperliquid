//
//  HyperliquidApp.swift
//  HyperExchange
//
//  Created by QingTeng on 16/6/26.
//

import SwiftUI

@main
struct HyperliquidApp: App {
    @StateObject private var virtualEngine = VirtualTradingEngine()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(virtualEngine)
                .preferredColorScheme(.dark)
                .tint(HLColor.mint)
        }
    }
}
