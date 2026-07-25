//
//  LearnModels.swift
//  HyperExchange
//
//  学习系统数据模型 — 含课程、进度、术语、任务、徽章、分析
//

import Foundation

// MARK: - 学习轨道（5 轨）

enum LearnTrack: String, CaseIterable, Identifiable, Codable {
    case basics, perps, risk, strategy, psychology
    var id: String { rawValue }
    var title: String {
        switch self {
        case .basics:      return "入门基础"
        case .perps:       return "合约进阶"
        case .risk:        return "风险管控"
        case .strategy:    return "实战策略"
        case .psychology:  return "交易心理"
        }
    }
    var subtitle: String {
        switch self {
        case .basics:      return "认识市场与虚拟资金"
        case .perps:       return "永续合约、资金费率与进阶概念"
        case .risk:        return "保证金、杠杆、仓位与强平"
        case .strategy:    return "止损止盈、订单与交易计划"
        case .psychology:  return "纪律、心态与复盘习惯"
        }
    }
    var systemImage: String {
        switch self {
        case .basics:      return "book.fill"
        case .perps:       return "arrow.up.arrow.down.circle.fill"
        case .risk:        return "exclamationmark.shield.fill"
        case .strategy:    return "target"
        case .psychology:  return "brain.head.profile"
        }
    }
    var color: String {
        switch self {
        case .basics:      return "00D4AA"  // mint
        case .perps:       return "3B82F6"  // blue
        case .risk:        return "EF4444"  // red
        case .strategy:    return "F59E0B"  // amber
        case .psychology:  return "8B5CF6"  // violet
        }
    }
}

enum LearnRelatedTab: String, Codable { case markets, trade, portfolio, learn }

// MARK: - 课程节

struct LearnSection: Identifiable, Hashable, Codable {
    let id: String
    let heading: String
    let body: String
    let callout: String?
    let analogy: String?
    let interactive: InteractiveDemo?  // 新增：交互式演示
}

/// 课程内的交互式演示（如杠杆滑块、保证金计算器）
struct InteractiveDemo: Codable, Hashable {
    let demoType: String          // "leverageSlider", "marginCalculator", "riskRewardCalculator" 等
    let title: String
    let description: String
}

// MARK: - 测验

struct LearnQuizItem: Identifiable, Hashable, Codable {
    let id: String
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}

// MARK: - 课程

struct LearnLesson: Identifiable, Hashable, Codable {
    let id: String
    let track: LearnTrack
    let title: String
    let durationMinutes: Int
    let summary: String
    let sections: [LearnSection]
    let quiz: [LearnQuizItem]
    let relatedTab: LearnRelatedTab?
    let taskIDs: [String]        // 新增：关联任务 ID
    let termIDs: [String]        // 新增：关联术语 ID
    let difficulty: LessonDifficulty
    
    var sectionCount: Int { sections.count }
}

enum LessonDifficulty: String, Codable, CaseIterable {
    case beginner, intermediate, advanced
    var title: String {
        switch self {
        case .beginner:     return "初级"
        case .intermediate: return "中级"
        case .advanced:     return "高级"
        }
    }
}

// MARK: - 学习进度

struct LearnProgress: Codable {
    var completedLessonIDs: Set<String> = []
    var quizScores: [String: Int] = [:]       // lessonID: 得分 0-100
    var lastOpenedLessonID: String?
    var completedCount: Int { completedLessonIDs.count }
    
    // 新增：学习行为数据
    var studyMinutes: [String: Double] = [:]   // lessonID: 累计学习分钟
    var lastStudyDate: [String: Date] = [:]     // lessonID: 最后学习日期
    var openCount: [String: Int] = [:]        // lessonID: 打开次数
}

// MARK: - 术语

struct DictionaryTerm: Identifiable, Hashable, Codable {
    let id: String
    let term: String
    let definition: String
    let explanation: String
    let example: String?
    let relatedLessonIDs: [String]
    let category: TermCategory
    let difficulty: TermDifficulty
}

enum TermCategory: String, CaseIterable, Codable, Identifiable {
    case general = "general"
    case order = "order"
    case margin = "margin"
    case leverage = "leverage"
    case liquidation = "liquidation"
    case risk = "risk"
    case funding = "funding"
    case psychology = "psychology"
    case strategy = "strategy"
    
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general:     return "通用"
        case .order:       return "订单"
        case .margin:      return "保证金"
        case .leverage:    return "杠杆"
        case .liquidation: return "强平"
        case .risk:        return "风控"
        case .funding:     return "资金费率"
        case .psychology:  return "心理"
        case .strategy:    return "策略"
        }
    }
}

enum TermDifficulty: String, Codable, CaseIterable {
    case beginner, intermediate, advanced
}

// MARK: - 引导式任务

struct GuidedTask: Identifiable, Hashable, Codable {
    let id: String
    let lessonID: String
    let title: String
    let description: String
    let taskType: TaskType
    let requirements: [TaskRequirement]
    let hint: String?
    let rewardXP: Int
    let isRequired: Bool       // 是否为完成课程必需
}

enum TaskType: String, Codable, CaseIterable, Identifiable {
    case virtualTrade = "virtualTrade"
    case setStopLoss = "setStopLoss"
    case setTakeProfit = "setTakeProfit"
    case analyzeRiskReward = "analyzeRiskReward"
    case calculatePosition = "calculatePosition"
    case readTerm = "readTerm"
    case quizPerfect = "quizPerfect"
    case avoidLiquidation = "avoidLiquidation"
    case maintainPosition = "maintainPosition"
    case useLeverage = "useLeverage"
    case fundingAwareness = "fundingAwareness"
    case completePlan = "completePlan"
    
    var id: String { rawValue }
    var title: String {
        switch self {
        case .virtualTrade:       return "虚拟交易"
        case .setStopLoss:        return "设置止损"
        case .setTakeProfit:      return "设置止盈"
        case .analyzeRiskReward:  return "风险收益分析"
        case .calculatePosition:  return "仓位计算"
        case .readTerm:           return "学习术语"
        case .quizPerfect:        return "满分测验"
        case .avoidLiquidation:   return "避免强平"
        case .maintainPosition:   return "维持持仓"
        case .useLeverage:        return "使用杠杆"
        case .fundingAwareness:   return "资金费率意识"
        case .completePlan:       return "完成交易计划"
        }
    }
}

struct TaskRequirement: Codable, Hashable {
    let metric: String         // "tradeCount", "leverageMin", "holdDuration", "quizScore", "readTermIDs"
    let target: Double         // 目标值
    let comparison: TaskComparison  // eq, gte, lte
}

enum TaskComparison: String, Codable {
    case eq, gte, lte
}

// MARK: - 任务状态

struct TaskProgress: Codable {
    var completedTaskIDs: Set<String> = []
    var taskProgress: [String: Double] = [:]   // taskID: 当前进度 0-100%
    var taskCompletionDates: [String: Date] = [:]
    var totalXP: Int = 0
}

// MARK: - 徽章

struct Badge: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let description: String
    let category: BadgeCategory
    let tier: BadgeTier
    let unlockCondition: UnlockCondition
    let systemImage: String
    let colorHex: String
}

enum BadgeCategory: String, CaseIterable, Codable, Identifiable {
    case learning = "learning"
    case trading = "trading"
    case risk = "risk"
    case mastery = "mastery"
    case special = "special"
    
    var id: String { rawValue }
    var title: String {
        switch self {
        case .learning: return "学习"
        case .trading:    return "交易"
        case .risk:       return "风控"
        case .mastery:    return "精通"
        case .special:    return "特殊"
        }
    }
}

enum BadgeTier: String, Codable, CaseIterable {
    case bronze, silver, gold, diamond
    var title: String {
        switch self {
        case .bronze:  return "铜"
        case .silver:  return "银"
        case .gold:    return "金"
        case .diamond: return "钻"
        }
    }
    var sortOrder: Int {
        switch self {
        case .bronze:  return 1
        case .silver:  return 2
        case .gold:    return 3
        case .diamond: return 4
        }
    }
}

enum UnlockCondition: Codable, Hashable {
    case lessonsCompleted(count: Int)
    case tradesCompleted(count: Int)
    case winRatePercent(Double)
    case avoidLiquidationStreak(Int)
    case riskRewardRatioMet(Double)
    case quizAverageScore(Int)
    case allLessonsInTrack(LearnTrack)
    case allBadgesInCategory(BadgeCategory)
    case tasksCompleted(count: Int)
    case special(conditionID: String)
    
    // Codable 实现
    enum CodingKeys: String, CodingKey {
        case type, value, track, category
    }
    
    enum ConditionType: String, Codable {
        case lessonsCompleted, tradesCompleted, winRatePercent, avoidLiquidationStreak
        case riskRewardRatioMet, quizAverageScore, allLessonsInTrack
        case allBadgesInCategory, tasksCompleted, special
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .lessonsCompleted(let count):
            try container.encode(ConditionType.lessonsCompleted, forKey: .type)
            try container.encode(count, forKey: .value)
        case .tradesCompleted(let count):
            try container.encode(ConditionType.tradesCompleted, forKey: .type)
            try container.encode(count, forKey: .value)
        case .winRatePercent(let rate):
            try container.encode(ConditionType.winRatePercent, forKey: .type)
            try container.encode(rate, forKey: .value)
        case .avoidLiquidationStreak(let streak):
            try container.encode(ConditionType.avoidLiquidationStreak, forKey: .type)
            try container.encode(streak, forKey: .value)
        case .riskRewardRatioMet(let ratio):
            try container.encode(ConditionType.riskRewardRatioMet, forKey: .type)
            try container.encode(ratio, forKey: .value)
        case .quizAverageScore(let score):
            try container.encode(ConditionType.quizAverageScore, forKey: .type)
            try container.encode(score, forKey: .value)
        case .allLessonsInTrack(let track):
            try container.encode(ConditionType.allLessonsInTrack, forKey: .type)
            try container.encode(track, forKey: .track)
        case .allBadgesInCategory(let category):
            try container.encode(ConditionType.allBadgesInCategory, forKey: .type)
            try container.encode(category, forKey: .category)
        case .tasksCompleted(let count):
            try container.encode(ConditionType.tasksCompleted, forKey: .type)
            try container.encode(count, forKey: .value)
        case .special(let conditionID):
            try container.encode(ConditionType.special, forKey: .type)
            try container.encode(conditionID, forKey: .value)
        }
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(ConditionType.self, forKey: .type)
        switch type {
        case .lessonsCompleted:
            self = .lessonsCompleted(count: try container.decode(Int.self, forKey: .value))
        case .tradesCompleted:
            self = .tradesCompleted(count: try container.decode(Int.self, forKey: .value))
        case .winRatePercent:
            self = .winRatePercent(try container.decode(Double.self, forKey: .value))
        case .avoidLiquidationStreak:
            self = .avoidLiquidationStreak(try container.decode(Int.self, forKey: .value))
        case .riskRewardRatioMet:
            self = .riskRewardRatioMet(try container.decode(Double.self, forKey: .value))
        case .quizAverageScore:
            self = .quizAverageScore(try container.decode(Int.self, forKey: .value))
        case .allLessonsInTrack:
            self = .allLessonsInTrack(try container.decode(LearnTrack.self, forKey: .track))
        case .allBadgesInCategory:
            self = .allBadgesInCategory(try container.decode(BadgeCategory.self, forKey: .category))
        case .tasksCompleted:
            self = .tasksCompleted(count: try container.decode(Int.self, forKey: .value))
        case .special:
            self = .special(conditionID: try container.decode(String.self, forKey: .value))
        }
    }
}

// MARK: - 徽章状态

struct BadgeProgress: Codable {
    var unlockedBadgeIDs: Set<String> = []
    var unlockDates: [String: Date] = [:]
    var newUnlocks: [String] = []  // 待展示的解锁列表（清空后消失）
}

// MARK: - 学习分析

struct LearningAnalytics: Codable {
    // 学习维度
    var totalStudyMinutes: Double = 0
    var lessonStudyMinutes: [String: Double] = [:]
    var lessonOpenCounts: [String: Int] = [:]
    var quizResults: [String: QuizResult] = [:]
    var dailyStudyMinutes: [String: Double] = [:]  // yyyy-MM-dd: 分钟
    
    // 交易维度
    var virtualTradeStats: VirtualTradeStats = VirtualTradeStats()
    var riskProfile: RiskProfile = RiskProfile()
    
    // 知识薄弱点
    var weakTopics: [String] = []
    var strongTopics: [String] = []
    var topicAccuracy: [String: Double] = [:]  // topic: 正确率
}

struct QuizResult: Codable {
    let score: Int          // 0-100
    let totalQuestions: Int
    let date: Date
    let mistakes: [String]  // 答错的 quiz item IDs
}

struct VirtualTradeStats: Codable {
    var totalTrades: Int = 0
    var longWinRate: Double = 0
    var shortWinRate: Double = 0
    var avgRiskReward: Double = 0
    var avgLeverageUsed: Double = 0
    var maxLeverageUsed: Double = 0
    var liquidationCount: Int = 0
    var maxDrawdownPercent: Double = 0
    var profitableTradeCount: Int = 0
    var losingTradeCount: Int = 0
    var avgHoldingDuration: Double = 0  // 分钟
    var totalFundingPaid: Double = 0
    var totalFundingReceived: Double = 0
}

struct RiskProfile: Codable {
    var avgLeverage: Double = 0
    var maxLeverageUsed: Double = 0
    var avgPositionSizePercent: Double = 0  // 仓位占余额比例
    var stopLossUsageRate: Double = 0         // 使用止损的比例
    var takeProfitUsageRate: Double = 0       // 使用止盈的比例
    var riskRewardAverage: Double = 0
    var conservativeScore: Int = 50           // 0-100，越高越保守
}

// MARK: - 学习分析事件（用于实时更新）

enum AnalyticsEvent {
    case lessonOpened(lessonID: String, duration: TimeInterval)
    case quizCompleted(lessonID: String, result: QuizResult)
    case virtualTrade(trade: VirtualTrade)
    case taskCompleted(taskID: String)
    case badgeUnlocked(badgeID: String)
    case termRead(termID: String)
}
