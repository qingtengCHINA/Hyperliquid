//
//  BadgeStore.swift
//  HyperExchange
//
//  徽章/成就系统状态管理：解锁检查、新徽章通知、进度查询。
//

import Foundation
import Combine

@MainActor
final class BadgeStore: ObservableObject {
    @Published private(set) var progress: BadgeProgress
    @Published private(set) var hasNewUnlocks: Bool = false
    
    private let key = "hl_badge_progress"
    
    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(BadgeProgress.self, from: data) {
            progress = decoded
        } else {
            progress = BadgeProgress()
        }
        hasNewUnlocks = !progress.newUnlocks.isEmpty
    }
    
    // MARK: - 查询
    
    func isUnlocked(_ badgeID: String) -> Bool {
        progress.unlockedBadgeIDs.contains(badgeID)
    }
    
    func unlockDate(_ badgeID: String) -> Date? {
        progress.unlockDates[badgeID]
    }
    
    var totalUnlocked: Int { progress.unlockedBadgeIDs.count }
    var totalBadges: Int { BadgeContent.badges.count }
    
    func unlockedBadges(in category: BadgeCategory) -> [Badge] {
        BadgeContent.badges(in: category).filter { isUnlocked($0.id) }
    }
    
    func lockedBadges(in category: BadgeCategory) -> [Badge] {
        BadgeContent.badges(in: category).filter { !isUnlocked($0.id) }
    }
    
    func categoryProgress(_ category: BadgeCategory) -> Double {
        let all = BadgeContent.badges(in: category)
        guard !all.isEmpty else { return 0 }
        let unlocked = all.filter { isUnlocked($0.id) }.count
        return Double(unlocked) / Double(all.count)
    }
    
    var newUnlocks: [String] { progress.newUnlocks }
    
    // MARK: - 解锁检查（由外部驱动）
    
    func checkAllUnlocks(
        lessonProgress: LearnProgress,
        taskProgress: TaskProgress,
        engine: VirtualTradingEngine? = nil
    ) -> [Badge] {
        var newlyUnlocked: [Badge] = []
        
        for badge in BadgeContent.badges {
            if isUnlocked(badge.id) { continue }
            if checkCondition(badge.unlockCondition, lessonProgress: lessonProgress, taskProgress: taskProgress, engine: engine) {
                unlock(badgeID: badge.id)
                newlyUnlocked.append(badge)
            }
        }
        
        // 特殊复合徽章检查
        newlyUnlocked += checkCompositeUnlocks(lessonProgress: lessonProgress, taskProgress: taskProgress, engine: engine)
        
        return newlyUnlocked
    }
    
    private func checkCondition(
        _ condition: UnlockCondition,
        lessonProgress: LearnProgress,
        taskProgress: TaskProgress,
        engine: VirtualTradingEngine?
    ) -> Bool {
        switch condition {
        case .lessonsCompleted(let count):
            return lessonProgress.completedCount >= count
        case .tradesCompleted(let count):
            return (engine?.portfolio.totalTrades ?? 0) >= count
        case .winRatePercent(let target):
            let winRate = engine?.winRate ?? 0
            return winRate >= target
        case .avoidLiquidationStreak(let streak):
            let currentStreak = calculateLiquidationStreak(engine: engine)
            return currentStreak >= streak
        case .riskRewardRatioMet(let ratio):
            return (engine?.tradeHistory.map { abs(($0.realizedPnL ?? 0) / 100) }.max() ?? 0) >= ratio
        case .quizAverageScore(let target):
            let scores = lessonProgress.quizScores.values
            guard !scores.isEmpty else { return false }
            let avg = Double(scores.reduce(0, +)) / Double(scores.count)
            return Int(avg) >= target
        case .allLessonsInTrack(let track):
            let trackLessons = LearnCurriculum.lessons(in: track).map { $0.id }
            return trackLessons.allSatisfy { lessonProgress.completedLessonIDs.contains($0) }
        case .allBadgesInCategory(let category):
            let bronzeIDs = BadgeContent.allBronzeIDs(in: category)
            return bronzeIDs.allSatisfy { isUnlocked($0) }
        case .tasksCompleted(let count):
            return taskProgress.completedTaskIDs.count >= count
        case .special(let conditionID):
            return checkSpecialCondition(conditionID, lessonProgress: lessonProgress, taskProgress: taskProgress, engine: engine)
        }
    }
    
    private func checkSpecialCondition(
        _ id: String,
        lessonProgress: LearnProgress,
        taskProgress: TaskProgress,
        engine: VirtualTradingEngine?
    ) -> Bool {
        switch id {
        case "first_profit":
            return engine?.portfolio.totalPnL ?? 0 > 0
        case "10_profits":
            return engine?.portfolio.winCount ?? 0 >= 10
        case "first_liquidation":
            return engine?.portfolio.liquidationCount ?? 0 >= 1
        case "leverage_5x":
            return engine?.positions.contains(where: { $0.leverage >= 5 }) ?? false
        case "leverage_20x":
            return engine?.positions.contains(where: { $0.leverage >= 20 }) ?? false
        case "10_stop_losses":
            return taskProgress.taskProgress["stopLossSetCount"] ?? 0 >= 10
        case "read_10_terms":
            if let data = UserDefaults.standard.data(forKey: "hl_dict_read"),
               let readIDs = try? JSONDecoder().decode(Set<String>.self, from: data) {
                return readIDs.count >= 10
            }
            return false
        case "read_all_terms":
            // Check if all dictionary terms have been read
            if let data = UserDefaults.standard.data(forKey: "hl_dict_read"),
               let readIDs = try? JSONDecoder().decode(Set<String>.self, from: data) {
                let allTermIDs = Set(DictionaryContent.terms.map { $0.id })
                return allTermIDs.isSubset(of: readIDs)
            }
            return false
        case "1000_xp":
            return taskProgress.totalXP >= 1000
        case "5000_xp":
            return taskProgress.totalXP >= 5000
        case "all_silver":
            let allSilver = BadgeContent.badges.filter { $0.tier == .silver }
            return allSilver.allSatisfy { isUnlocked($0.id) }
        case "all_gold":
            let allGold = BadgeContent.badges.filter { $0.tier == .gold }
            return allGold.allSatisfy { isUnlocked($0.id) }
        default:
            return false
        }
    }
    
    private func checkCompositeUnlocks(
        lessonProgress: LearnProgress,
        taskProgress: TaskProgress,
        engine: VirtualTradingEngine?
    ) -> [Badge] {
        // Composite badges (e.g. "术语大师") are handled via .special conditions above.
        return []
    }
    
    private func calculateLiquidationStreak(engine: VirtualTradingEngine?) -> Int {
        guard let history = engine?.tradeHistory else { return 0 }
        var streak = 0
        for trade in history.reversed() {
            if trade.isLiquidated { break }
            streak += 1
        }
        return streak
    }
    
    // MARK: - 解锁操作
    
    private func unlock(badgeID: String) {
        progress.unlockedBadgeIDs.insert(badgeID)
        progress.unlockDates[badgeID] = Date()
        progress.newUnlocks.append(badgeID)
        hasNewUnlocks = true
        save()
    }
    
    func clearNewUnlocks() {
        progress.newUnlocks.removeAll()
        hasNewUnlocks = false
        save()
    }
    
    // MARK: - 持久化
    
    private func save() {
        if let data = try? JSONEncoder().encode(progress) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
