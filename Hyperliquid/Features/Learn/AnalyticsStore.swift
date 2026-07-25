//
//  AnalyticsStore.swift
//  HyperExchange
//
//  学习分析数据聚合：收集学习行为、交易数据，生成知识薄弱点和表现报告。
//

import Foundation
import Combine

@MainActor
final class AnalyticsStore: ObservableObject {
    @Published private(set) var analytics: LearningAnalytics
    
    private let key = "hl_analytics"
    
    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(LearningAnalytics.self, from: data) {
            analytics = decoded
        } else {
            analytics = LearningAnalytics()
        }
    }
    
    // MARK: - 事件记录
    
    func record(_ event: AnalyticsEvent) {
        switch event {
        case .lessonOpened(let lessonID, let duration):
            recordLessonStudy(lessonID: lessonID, duration: duration)
            
        case .quizCompleted(let lessonID, let result):
            analytics.quizResults[lessonID] = result
            updateTopicAccuracy()
            
        case .virtualTrade(let trade):
            updateTradeStats(trade: trade)
            
        case .taskCompleted:
            // 任务完成已计入 TaskProgress
            break
            
        case .badgeUnlocked:
            // 徽章解锁已计入 BadgeProgress
            break
            
        case .termRead:
            // 术语阅读已计入 DictionaryStore
            break
        }
        
        save()
    }
    
    // MARK: - 学习时长
    
    func recordLessonStudy(lessonID: String, duration: TimeInterval) {
        let minutes = duration / 60
        analytics.totalStudyMinutes += minutes
        analytics.lessonStudyMinutes[lessonID, default: 0] += minutes
        analytics.lessonOpenCounts[lessonID, default: 0] += 1
        
        let dateKey = Self.dateKey(Date())
        analytics.dailyStudyMinutes[dateKey, default: 0] += minutes
        
        save()
    }
    
    // MARK: - 测验分析
    
    private func updateTopicAccuracy() {
        // 按课程轨道统计正确率
        var topicScores: [String: (correct: Int, total: Int)] = [:]
        
        for (lessonID, result) in analytics.quizResults {
            guard let lesson = LearnCurriculum.lesson(id: lessonID) else { continue }
            let trackKey = lesson.track.rawValue
            let correct = result.totalQuestions - result.mistakes.count
            topicScores[trackKey, default: (0, 0)].correct += correct
            topicScores[trackKey, default: (0, 0)].total += result.totalQuestions
        }
        
        analytics.topicAccuracy.removeAll()
        analytics.strongTopics.removeAll()
        analytics.weakTopics.removeAll()
        
        for (topic, scores) in topicScores {
            let accuracy = scores.total > 0 ? Double(scores.correct) / Double(scores.total) : 0
            analytics.topicAccuracy[topic] = accuracy
            if accuracy >= 0.8 {
                analytics.strongTopics.append(topic)
            } else if accuracy < 0.6 {
                analytics.weakTopics.append(topic)
            }
        }
    }
    
    // MARK: - 交易统计
    
    func updateTradeStats(trade: VirtualTrade) {
        let stats = analytics.virtualTradeStats
        var newStats = stats

        newStats.totalTrades += 1

        if let pnl = trade.realizedPnL {
            if pnl > 0 {
                newStats.profitableTradeCount += 1
            } else {
                newStats.losingTradeCount += 1
            }
        }

        newStats.maxLeverageUsed = max(newStats.maxLeverageUsed, trade.leverage)

        // Incremental rolling average of leverage across all trades.
        let n = Double(newStats.totalTrades)
        newStats.avgLeverageUsed += (trade.leverage - newStats.avgLeverageUsed) / n

        analytics.virtualTradeStats = newStats
        updateRiskProfile()
    }
    
    func syncWithEngine(_ engine: VirtualTradingEngine) {
        var stats = analytics.virtualTradeStats
        stats.totalTrades = engine.portfolio.totalTrades
        stats.maxDrawdownPercent = engine.portfolio.maxDrawdownPercent
        stats.liquidationCount = engine.portfolio.liquidationCount
        stats.totalFundingPaid = engine.portfolio.totalFundingPaid
        stats.totalFundingReceived = engine.portfolio.totalFundingReceived
        
        let totalClosed = engine.portfolio.winCount + engine.portfolio.lossCount
        if totalClosed > 0 {
            // 胜率按已平仓交易计算
        }
        
        analytics.virtualTradeStats = stats
        updateRiskProfile()
        save()
    }
    
    private func updateRiskProfile() {
        let stats = analytics.virtualTradeStats
        var profile = analytics.riskProfile
        
        profile.maxLeverageUsed = stats.maxLeverageUsed
        
        if stats.totalTrades > 0 {
            let winRate = Double(stats.profitableTradeCount) / Double(stats.totalTrades)
            // 保守分数：胜率越高、杠杆越低、止损使用越多 → 分数越高
            let leverageScore = max(0, 100 - Int(stats.avgLeverageUsed * 2))
            let winRateScore = Int(winRate * 100)
            profile.conservativeScore = min(100, (leverageScore + winRateScore) / 2)
        }
        
        analytics.riskProfile = profile
    }
    
    // MARK: - 查询
    
    func weeklyStudyMinutes() -> Double {
        let calendar = Calendar.current
        let now = Date()
        var total = 0.0
        for dayOffset in 0..<7 {
            if let date = calendar.date(byAdding: .day, value: -dayOffset, to: now) {
                total += analytics.dailyStudyMinutes[Self.dateKey(date)] ?? 0
            }
        }
        return total
    }
    
    func monthlyStudyMinutes() -> Double {
        let calendar = Calendar.current
        let now = Date()
        var total = 0.0
        for dayOffset in 0..<30 {
            if let date = calendar.date(byAdding: .day, value: -dayOffset, to: now) {
                total += analytics.dailyStudyMinutes[Self.dateKey(date)] ?? 0
            }
        }
        return total
    }
    
    func trackAccuracy(_ track: LearnTrack) -> Double {
        analytics.topicAccuracy[track.rawValue] ?? 0
    }
    
    func studyStreakDays() -> Int {
        let calendar = Calendar.current
        var streak = 0
        for dayOffset in 0..<365 {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { break }
            let key = Self.dateKey(date)
            if (analytics.dailyStudyMinutes[key] ?? 0) > 0 {
                streak += 1
            } else {
                break
            }
        }
        return streak
    }
    
    // MARK: - 辅助
    
    private static func dateKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    private func save() {
        if let data = try? JSONEncoder().encode(analytics) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
