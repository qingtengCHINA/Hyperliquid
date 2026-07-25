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
    @StateObject private var learnProgress = LearnProgressStore()
    @StateObject private var dictionaryStore = DictionaryStore()
    @StateObject private var taskStore = GuidedTaskStore()
    @StateObject private var badgeStore = BadgeStore()
    @StateObject private var analyticsStore = AnalyticsStore()
    @StateObject private var journalStore = TradeJournalStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(virtualEngine)
                .environmentObject(learnProgress)
                .environmentObject(dictionaryStore)
                .environmentObject(taskStore)
                .environmentObject(badgeStore)
                .environmentObject(analyticsStore)
                .environmentObject(journalStore)
                .preferredColorScheme(.dark)
                .tint(HLColor.mint)
        }
    }
}
