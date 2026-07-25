//
//  GuidedTaskContent.swift
//  HyperExchange
//
//  每课关联的引导式练习任务定义。
//  任务驱动用户在学习模块中完成实际操作，然后由虚拟引擎验证。
//

import Foundation

enum GuidedTaskContent {
    static let tasks: [GuidedTask] = [
        // MARK: - 入门基础
        GuidedTask(id: "task-basics-market-1", lessonID: "basics-market", title: "观察一个交易对", description: "在市场页选择任意一个交易对，观察其价格和 24h 涨跌幅。", taskType: .readTerm, requirements: [TaskRequirement(metric: "readTermIDs", target: 1, comparison: .gte)], hint: "点击底部「市场」Tab，浏览列表并点击任意币种。", rewardXP: 50, isRequired: true),
        
        GuidedTask(id: "task-basics-market-2", lessonID: "basics-market", title: "看懂买卖价差", description: "在币种详情页观察订单簿，找出当前买一和卖一的价格。", taskType: .readTerm, requirements: [TaskRequirement(metric: "viewOrderBook", target: 1, comparison: .gte)], hint: "进入币种详情，切换到「订单簿」Tab。", rewardXP: 50, isRequired: false),
        
        GuidedTask(id: "task-basics-spot-1", lessonID: "basics-spot", title: "认识现货与合约区别", description: "在市场页分别查看一个现货和一个永续合约，对比它们的展示方式。", taskType: .readTerm, requirements: [TaskRequirement(metric: "switchMarketType", target: 2, comparison: .gte)], hint: "在市场页顶部切换分类标签。", rewardXP: 50, isRequired: false),
        
        GuidedTask(id: "task-basics-orderbook-1", lessonID: "basics-orderbook", title: "观察订单簿深度", description: "选择一个热门交易对，查看订单簿中买卖双方的挂单深度。", taskType: .readTerm, requirements: [TaskRequirement(metric: "viewOrderBook", target: 1, comparison: .gte)], hint: "进入任意币种详情，切换到订单簿。", rewardXP: 50, isRequired: true),
        
        // MARK: - 合约进阶
        GuidedTask(id: "task-perps-intro-1", lessonID: "perps-intro", title: "查看资金费率", description: "在币种详情页找到当前资金费率，理解其正负含义。", taskType: .fundingAwareness, requirements: [TaskRequirement(metric: "viewFundingRate", target: 1, comparison: .gte)], hint: "进入永续合约详情页，查看资金费率信息。", rewardXP: 75, isRequired: true),
        
        GuidedTask(id: "task-perps-longshort-1", lessonID: "perps-long-short", title: "完成第一笔虚拟做多", description: "使用虚拟余额完成一笔做多交易（任意币种、任意数量）。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "tradeCount", target: 1, comparison: .gte)], hint: "切换到「交易」Tab，选择买入/做多，输入数量，确认。", rewardXP: 100, isRequired: true),
        
        GuidedTask(id: "task-perps-longshort-2", lessonID: "perps-long-short", title: "完成一笔虚拟做空", description: "使用虚拟余额完成一笔做空交易。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "shortTradeCount", target: 1, comparison: .gte)], hint: "在交易页选择卖出/做空，输入数量，确认。", rewardXP: 100, isRequired: true),
        
        GuidedTask(id: "task-perps-funding-1", lessonID: "perps-funding", title: "计算资金费率成本", description: "假设你持有 10,000 USDC 的多单，当前资金费率 0.01%，计算 24 小时资金成本。", taskType: .fundingAwareness, requirements: [TaskRequirement(metric: "fundingQuizCorrect", target: 1, comparison: .gte)], hint: "10,000 × 0.01% × 3 = 3 USDC。在课程中查看计算示例。", rewardXP: 75, isRequired: false),
        
        GuidedTask(id: "task-perps-funding-2", lessonID: "perps-funding", title: "持仓经历一次资金费率结算", description: "在虚拟交易中持有一个仓位超过 8 小时（模拟时间），观察资金费率对余额的影响。", taskType: .fundingAwareness, requirements: [TaskRequirement(metric: "fundingSettlementsExperienced", target: 1, comparison: .gte)], hint: "保持持仓，等待虚拟引擎的资金费率结算。", rewardXP: 100, isRequired: false),
        
        GuidedTask(id: "task-perps-markprice-1", lessonID: "perps-mark-price", title: "对比标记价格与现货价格", description: "观察 BTC 永续合约的标记价格和现货价格，理解两者的关系。", taskType: .readTerm, requirements: [TaskRequirement(metric: "compareMarkSpot", target: 1, comparison: .gte)], hint: "在详情页同时观察标记价格和现货参考。", rewardXP: 75, isRequired: false),
        
        GuidedTask(id: "task-perps-vs-delivery", lessonID: "perps-vs-delivery", title: "识别永续与交割合约", description: "在市场页分别找到一个永续合约和一个交割合约（如有），对比它们的展示差异。", taskType: .readTerm, requirements: [TaskRequirement(metric: "identifyPerpVsDelivery", target: 1, comparison: .gte)], hint: "观察合约名称中是否有交割日期。", rewardXP: 75, isRequired: false),
        
        // MARK: - 风险管控
        GuidedTask(id: "task-risk-margin-1", lessonID: "risk-margin", title: "查看保证金占用", description: "在虚拟交易开仓后，查看账户页中「已用保证金」和「可用保证金」的变化。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "viewMarginUsage", target: 1, comparison: .gte)], hint: "开仓后切换到「账户」Tab，查看保证金详情。", rewardXP: 75, isRequired: true),
        
        GuidedTask(id: "task-risk-leverage-1", lessonID: "risk-leverage", title: "使用杠杆开仓", description: "在交易页选择 5x 或更高杠杆，完成一笔杠杆交易。", taskType: .useLeverage, requirements: [TaskRequirement(metric: "leverageMin", target: 5, comparison: .gte)], hint: "在交易页调整杠杆滑块到 5x 或更高。", rewardXP: 100, isRequired: true),
        
        GuidedTask(id: "task-risk-liquidation-1", lessonID: "risk-liquidation", title: "查看强平价格", description: "开仓后，在持仓详情中查看强平价格的计算。", taskType: .readTerm, requirements: [TaskRequirement(metric: "viewLiquidationPrice", target: 1, comparison: .gte)], hint: "在持仓列表中点击任意仓位，查看强平价格。", rewardXP: 75, isRequired: true),
        
        GuidedTask(id: "task-risk-liquidation-2", lessonID: "risk-liquidation", title: "避免被强平", description: "在 10x 以上杠杆的仓位中，当价格接近强平价时主动减仓或追加保证金（模拟）。", taskType: .avoidLiquidation, requirements: [TaskRequirement(metric: "avoidLiquidationStreak", target: 1, comparison: .gte)], hint: "当保证金率降低时，减仓或平仓。", rewardXP: 150, isRequired: false),
        
        GuidedTask(id: "task-risk-position-1", lessonID: "risk-position", title: "计算合理仓位", description: "你的账户有 10,000 USDC，按 2% 规则，如果止损距离 5%，你应该开多少仓位？", taskType: .calculatePosition, requirements: [TaskRequirement(metric: "positionQuizCorrect", target: 1, comparison: .gte)], hint: "最大亏损 = 10,000 × 2% = 200。仓位 = 200 / 5% = 4,000 USDC。", rewardXP: 100, isRequired: false),
        
        GuidedTask(id: "task-risk-position-2", lessonID: "risk-position", title: "实践金字塔加仓", description: "在虚拟交易中，对一个盈利仓位进行金字塔加仓（至少加两次）。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "pyramidAddCount", target: 2, comparison: .gte)], hint: "开仓后价格上涨，再追加更小仓位。", rewardXP: 150, isRequired: false),
        
        GuidedTask(id: "task-risk-riskreward-1", lessonID: "risk-riskreward", title: "设定 1:2 的风险收益比", description: "在虚拟交易中设置一个止损和止盈，使风险收益比至少达到 1:2。", taskType: .analyzeRiskReward, requirements: [TaskRequirement(metric: "riskRewardRatioMin", target: 2, comparison: .gte)], hint: "如果风险（止损距离）是 1,000，收益（止盈距离）至少是 2,000。", rewardXP: 125, isRequired: true),
        
        GuidedTask(id: "task-risk-riskreward-2", lessonID: "risk-riskreward", title: "分析期望值", description: "如果胜率 40%，平均盈利 500，平均亏损 200，期望值是多少？", taskType: .analyzeRiskReward, requirements: [TaskRequirement(metric: "expectancyQuizCorrect", target: 1, comparison: .gte)], hint: "0.4×500 - 0.6×200 = 200 - 120 = +80。期望值为正。", rewardXP: 100, isRequired: false),
        
        GuidedTask(id: "task-risk-marginmode-1", lessonID: "risk-margin-mode", title: "对比全仓与逐仓", description: "在虚拟交易中分别用全仓和逐仓模式开两个仓位，对比它们的保证金占用和强平风险。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "bothMarginModesUsed", target: 1, comparison: .gte)], hint: "在交易页切换保证金模式，分别开仓。", rewardXP: 125, isRequired: false),
        
        // MARK: - 实战策略
        GuidedTask(id: "task-strategy-orders-1", lessonID: "strategy-orders", title: "使用市价单开仓", description: "用市价单完成一笔虚拟交易。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "marketOrderCount", target: 1, comparison: .gte)], hint: "在交易页选择市价单。", rewardXP: 75, isRequired: true),
        
        GuidedTask(id: "task-strategy-orders-2", lessonID: "strategy-orders", title: "挂一个限价单", description: "用限价单挂一个低于当前价的买单（或高于当前价的卖单）。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "limitOrderCount", target: 1, comparison: .gte)], hint: "选择限价单，设定目标价格，提交。", rewardXP: 75, isRequired: true),
        
        GuidedTask(id: "task-strategy-pnl-1", lessonID: "strategy-pnl", title: "平仓实现盈利", description: "在账户页对任意盈利仓位进行平仓，查看已实现盈亏。", taskType: .virtualTrade, requirements: [TaskRequirement(metric: "profitableCloseCount", target: 1, comparison: .gte)], hint: "在持仓列表中点击「平仓」按钮。", rewardXP: 100, isRequired: false),
        
        GuidedTask(id: "task-strategy-stoploss-1", lessonID: "strategy-stoploss", title: "设置止损单", description: "在交易页为持仓设置一个止损单（止损市价单）。", taskType: .setStopLoss, requirements: [TaskRequirement(metric: "stopLossSetCount", target: 1, comparison: .gte)], hint: "在交易页或持仓详情中找到「止损」设置。", rewardXP: 125, isRequired: true),
        
        GuidedTask(id: "task-strategy-stoploss-2", lessonID: "strategy-stoploss", title: "让止损触发", description: "在虚拟交易中让设置的止损单触发并成交，体验止损的执行过程。", taskType: .setStopLoss, requirements: [TaskRequirement(metric: "stopLossTriggeredCount", target: 1, comparison: .gte)], hint: "价格向不利方向移动，直到触发止损价。", rewardXP: 150, isRequired: false),
        
        GuidedTask(id: "task-strategy-takeprofit-1", lessonID: "strategy-takeprofit", title: "设置止盈单", description: "在交易页为持仓设置一个止盈单。", taskType: .setTakeProfit, requirements: [TaskRequirement(metric: "takeProfitSetCount", target: 1, comparison: .gte)], hint: "在交易页或持仓详情中找到「止盈」设置。", rewardXP: 125, isRequired: true),
        
        GuidedTask(id: "task-strategy-plan-1", lessonID: "strategy-plan", title: "完成一份完整交易计划", description: "在虚拟交易中执行一个包含入场、止损、止盈、仓位大小的完整计划。", taskType: .completePlan, requirements: [
            TaskRequirement(metric: "planEntryExecuted", target: 1, comparison: .gte),
            TaskRequirement(metric: "planStopLossSet", target: 1, comparison: .gte),
            TaskRequirement(metric: "planTakeProfitSet", target: 1, comparison: .gte)
        ], hint: "开仓前先确定：入场价、止损价、止盈价、仓位大小。", rewardXP: 200, isRequired: true),
        
        // MARK: - 交易心理
        GuidedTask(id: "task-psychology-fomo-1", lessonID: "psychology-fomo", title: "识别 FOMO 情景", description: "在课程测验中正确识别 FOMO 和理性交易的情景差异。", taskType: .quizPerfect, requirements: [TaskRequirement(metric: "fomoQuizCorrect", target: 1, comparison: .gte)], hint: "认真完成课程测验。", rewardXP: 75, isRequired: true),
        
        GuidedTask(id: "task-psychology-discipline-1", lessonID: "psychology-discipline", title: "执行交易计划纪律", description: "在虚拟交易中严格执行预设的止损，即使你觉得价格会反弹。", taskType: .setStopLoss, requirements: [TaskRequirement(metric: "disciplineStopLossExecuted", target: 1, comparison: .gte)], hint: "设置止损后，不要取消或修改。", rewardXP: 150, isRequired: true),
        
        GuidedTask(id: "task-psychology-journaling-1", lessonID: "psychology-journaling", title: "记录一次交易日志", description: "在账户学习分析中记录一次虚拟交易的决策过程、情绪状态和复盘。", taskType: .readTerm, requirements: [TaskRequirement(metric: "tradeJournalEntry", target: 1, comparison: .gte)], hint: "在账户分析页找到交易日志入口。", rewardXP: 100, isRequired: false),
        
        GuidedTask(id: "task-psychology-mindset-1", lessonID: "psychology-mindset", title: "连续 5 天打开学习", description: "连续 5 天每天打开学习模块至少一次。", taskType: .readTerm, requirements: [TaskRequirement(metric: "consecutiveStudyDays", target: 5, comparison: .gte)], hint: "每天花几分钟学习或练习。", rewardXP: 200, isRequired: false),
    ]
    
    static func tasks(for lessonID: String) -> [GuidedTask] {
        tasks.filter { $0.lessonID == lessonID }
    }
    
    static func task(id: String) -> GuidedTask? {
        tasks.first { $0.id == id }
    }
    
    static func allTaskIDs(for lessonID: String) -> [String] {
        tasks(for: lessonID).map { $0.id }
    }
}
