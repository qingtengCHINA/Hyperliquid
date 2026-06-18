//
//  HyperliquidApp.swift
//  Hyperliquid
//
//  Created by QingTeng on 16/6/26.
//

import AppIntents
import SwiftUI

@main
struct HyperliquidApp: App {
    @StateObject private var wallet = WalletManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(wallet)
                .preferredColorScheme(.dark)
                .tint(HLColor.mint)
        }
    }
}
