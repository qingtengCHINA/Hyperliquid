//
//  BadgeContent.swift
//  HyperExchange
//
//  20+ 徽章定义，覆盖学习、交易、风控、精通、特殊五个维度。
//

import Foundation

enum BadgeContent {
    static let badges: [Badge] = [
        // MARK: - 学习徽章 (Learning)
        Badge(id: "badge-first-lesson", name: "初次起步", description: "完成第一门课程", category: .learning, tier: .bronze, unlockCondition: .lessonsCompleted(count: 1), systemImage: "book.fill", colorHex: "CD7F32"),
        Badge(id: "badge-5-lessons", name: "学有所成", description: "完成 5 门课程", category: .learning, tier: .bronze, unlockCondition: .lessonsCompleted(count: 5), systemImage: "books.vertical.fill", colorHex: "CD7F32"),
        Badge(id: "badge-10-lessons", name: "勤学苦练", description: "完成 10 门课程", category: .learning, tier: .silver, unlockCondition: .lessonsCompleted(count: 10), systemImage: "graduationcap.fill", colorHex: "C0C0C0"),
        Badge(id: "badge-20-lessons", name: "博学多才", description: "完成 20 门课程", category: .learning, tier: .gold, unlockCondition: .lessonsCompleted(count: 20), systemImage: "medal.fill", colorHex: "FFD700"),
        Badge(id: "badge-all-lessons", name: "学富五车", description: "完成全部 28 门课程", category: .learning, tier: .diamond, unlockCondition: .lessonsCompleted(count: 28), systemImage: "crown.fill", colorHex: "B9F2FF"),
        
        Badge(id: "badge-basics-master", name: "基础扎实", description: "完成全部入门基础课程", category: .learning, tier: .bronze, unlockCondition: .allLessonsInTrack(.basics), systemImage: "building.columns.fill", colorHex: "CD7F32"),
        Badge(id: "badge-perps-master", name: "合约专家", description: "完成全部合约进阶课程", category: .learning, tier: .silver, unlockCondition: .allLessonsInTrack(.perps), systemImage: "arrow.up.arrow.down.circle.fill", colorHex: "C0C0C0"),
        Badge(id: "badge-risk-master", name: "风控达人", description: "完成全部风险管控课程", category: .learning, tier: .silver, unlockCondition: .allLessonsInTrack(.risk), systemImage: "shield.checkered", colorHex: "C0C0C0"),
        Badge(id: "badge-strategy-master", name: "策略大师", description: "完成全部实战策略课程", category: .learning, tier: .gold, unlockCondition: .allLessonsInTrack(.strategy), systemImage: "target", colorHex: "FFD700"),
        Badge(id: "badge-psychology-master", name: "心智强者", description: "完成全部交易心理课程", category: .learning, tier: .gold, unlockCondition: .allLessonsInTrack(.psychology), systemImage: "brain.head.profile", colorHex: "FFD700"),
        
        Badge(id: "badge-quiz-perfect-5", name: "五连满分", description: "5 次测验获得满分", category: .learning, tier: .silver, unlockCondition: .quizAverageScore(100), systemImage: "checkmark.seal.fill", colorHex: "C0C0C0"),
        
        // MARK: - 交易徽章 (Trading)
        Badge(id: "badge-first-trade", name: "初出茅庐", description: "完成第一笔虚拟交易", category: .trading, tier: .bronze, unlockCondition: .tradesCompleted(count: 1), systemImage: "arrow.left.arrow.right", colorHex: "CD7F32"),
        Badge(id: "badge-10-trades", name: "交易新手", description: "完成 10 笔虚拟交易", category: .trading, tier: .bronze, unlockCondition: .tradesCompleted(count: 10), systemImage: "chart.line.uptrend.xyaxis", colorHex: "CD7F32"),
        Badge(id: "badge-50-trades", name: "交易熟手", description: "完成 50 笔虚拟交易", category: .trading, tier: .silver, unlockCondition: .tradesCompleted(count: 50), systemImage: "chart.bar.fill", colorHex: "C0C0C0"),
        Badge(id: "badge-100-trades", name: "交易行家", description: "完成 100 笔虚拟交易", category: .trading, tier: .gold, unlockCondition: .tradesCompleted(count: 100), systemImage: "chart.line.uptrend.xyaxis.circle.fill", colorHex: "FFD700"),
        
        Badge(id: "badge-win-rate-50", name: "稳操胜券", description: "虚拟交易胜率超过 50%", category: .trading, tier: .silver, unlockCondition: .winRatePercent(0.50), systemImage: "percent", colorHex: "C0C0C0"),
        Badge(id: "badge-win-rate-60", name: "常胜将军", description: "虚拟交易胜率超过 60%", category: .trading, tier: .gold, unlockCondition: .winRatePercent(0.60), systemImage: "trophy.fill", colorHex: "FFD700"),
        
        Badge(id: "badge-first-profit", name: "初尝胜果", description: "实现第一笔盈利", category: .trading, tier: .bronze, unlockCondition: .special(conditionID: "first_profit"), systemImage: "dollarsign.circle.fill", colorHex: "CD7F32"),
        Badge(id: "badge-10-profits", name: "积少成多", description: "累计 10 笔盈利交易", category: .trading, tier: .silver, unlockCondition: .special(conditionID: "10_profits"), systemImage: "dollarsign.square.fill", colorHex: "C0C0C0"),
        
        // MARK: - 风控徽章 (Risk)
        Badge(id: "badge-first-liquidation", name: "血的教训", description: "经历一次强平（学费最宝贵）", category: .risk, tier: .bronze, unlockCondition: .special(conditionID: "first_liquidation"), systemImage: "flame.fill", colorHex: "CD7F32"),
        Badge(id: "badge-avoid-liquidation-10", name: "绝地求生", description: "连续 10 笔交易未被强平", category: .risk, tier: .silver, unlockCondition: .avoidLiquidationStreak(10), systemImage: "lifepreserver", colorHex: "C0C0C0"),
        Badge(id: "badge-avoid-liquidation-50", name: "生存专家", description: "连续 50 笔交易未被强平", category: .risk, tier: .gold, unlockCondition: .avoidLiquidationStreak(50), systemImage: "shield.lefthalf.fill", colorHex: "FFD700"),
        
        Badge(id: "badge-leverage-5", name: "杠杆初试", description: "使用 5x 以上杠杆完成交易", category: .risk, tier: .bronze, unlockCondition: .special(conditionID: "leverage_5x"), systemImage: "arrow.up.forward", colorHex: "CD7F32"),
        Badge(id: "badge-leverage-20", name: "杠杆高手", description: "使用 20x 以上杠杆完成交易", category: .risk, tier: .silver, unlockCondition: .special(conditionID: "leverage_20x"), systemImage: "arrow.up.forward.circle.fill", colorHex: "C0C0C0"),
        
        Badge(id: "badge-risk-reward-2", name: "风险收益大师", description: "完成一笔风险收益比 1:2 的交易", category: .risk, tier: .silver, unlockCondition: .riskRewardRatioMet(2.0), systemImage: "scale.3d", colorHex: "C0C0C0"),
        Badge(id: "badge-risk-reward-3", name: "风险收益宗师", description: "完成一笔风险收益比 1:3 的交易", category: .risk, tier: .gold, unlockCondition: .riskRewardRatioMet(3.0), systemImage: "scale.3d.fill", colorHex: "FFD700"),
        
        Badge(id: "badge-stop-loss-user", name: "止损卫士", description: "在 10 笔交易中使用止损", category: .risk, tier: .silver, unlockCondition: .special(conditionID: "10_stop_losses"), systemImage: "hand.raised.fill", colorHex: "C0C0C0"),
        
        // MARK: - 精通徽章 (Mastery)
        Badge(id: "badge-all-bronze", name: "初窥门径", description: "获得所有铜徽章", category: .mastery, tier: .silver, unlockCondition: .allBadgesInCategory(.learning), systemImage: "circle.grid.cross.fill", colorHex: "C0C0C0"),
        Badge(id: "badge-all-silver", name: "登堂入室", description: "获得所有银徽章", category: .mastery, tier: .gold, unlockCondition: .special(conditionID: "all_silver"), systemImage: "star.circle.fill", colorHex: "FFD700"),
        Badge(id: "badge-all-gold", name: "登峰造极", description: "获得所有金徽章", category: .mastery, tier: .diamond, unlockCondition: .special(conditionID: "all_gold"), systemImage: "sparkles", colorHex: "B9F2FF"),
        
        // MARK: - 特殊徽章 (Special)
        Badge(id: "badge-task-5", name: "任务达人", description: "完成 5 个引导式任务", category: .special, tier: .bronze, unlockCondition: .tasksCompleted(count: 5), systemImage: "checklist", colorHex: "CD7F32"),
        Badge(id: "badge-task-20", name: "任务专家", description: "完成 20 个引导式任务", category: .special, tier: .silver, unlockCondition: .tasksCompleted(count: 20), systemImage: "checklist.checked", colorHex: "C0C0C0"),
        Badge(id: "badge-task-all", name: "任务全通", description: "完成全部引导式任务", category: .special, tier: .gold, unlockCondition: .tasksCompleted(count: 30), systemImage: "checkmark.circle.badge.checkmark", colorHex: "FFD700"),
        
        Badge(id: "badge-dictionary-10", name: "术语学徒", description: "阅读 10 个术语", category: .special, tier: .bronze, unlockCondition: .special(conditionID: "read_10_terms"), systemImage: "text.book.closed.fill", colorHex: "CD7F32"),
        Badge(id: "badge-dictionary-all", name: "术语大师", description: "阅读全部术语", category: .special, tier: .gold, unlockCondition: .special(conditionID: "read_all_terms"), systemImage: "character.book.closed.fill", colorHex: "FFD700"),
        
        Badge(id: "badge-1000-xp", name: "千分达人", description: "累计获得 1000 XP", category: .special, tier: .silver, unlockCondition: .special(conditionID: "1000_xp"), systemImage: "bolt.fill", colorHex: "C0C0C0"),
        Badge(id: "badge-5000-xp", name: "万分宗师", description: "累计获得 5000 XP", category: .special, tier: .gold, unlockCondition: .special(conditionID: "5000_xp"), systemImage: "bolt.circle.fill", colorHex: "FFD700"),
    ]
    
    static func badge(id: String) -> Badge? {
        badges.first { $0.id == id }
    }
    
    static func badges(in category: BadgeCategory) -> [Badge] {
        badges.filter { $0.category == category }
    }
    
    static func allBronzeIDs(in category: BadgeCategory) -> [String] {
        badges.filter { $0.category == category && $0.tier == .bronze }.map { $0.id }
    }
    
    static func allSilverIDs(in category: BadgeCategory) -> [String] {
        badges.filter { $0.category == category && $0.tier == .silver }.map { $0.id }
    }
    
    static func allGoldIDs(in category: BadgeCategory) -> [String] {
        badges.filter { $0.category == category && $0.tier == .gold }.map { $0.id }
    }
    
    static func allDiamondIDs(in category: BadgeCategory) -> [String] {
        badges.filter { $0.category == category && $0.tier == .diamond }.map { $0.id }
    }
}
