//
//  GuidedTaskStore.swift
//  HyperExchange
//
//  引导式任务状态管理：进度跟踪、完成检查、与虚拟引擎联动。
//

import Foundation
import Combine

@MainActor
final class GuidedTaskStore: ObservableObject {
    @Published private(set) var progress: TaskProgress
    @Published private(set) var activeTaskIDs: [String] = []
    
    private let key = "hl_task_progress"
    private var engine: VirtualTradingEngine?
    
    init(engine: VirtualTradingEngine? = nil) {
        self.engine = engine
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(TaskProgress.self, from: data) {
            progress = decoded
        } else {
            progress = TaskProgress()
        }
        refreshActiveTasks()
    }
    
    func bindEngine(_ engine: VirtualTradingEngine) {
        self.engine = engine
    }
    
    // MARK: - 查询
    
    func tasks(for lessonID: String) -> [GuidedTask] {
        GuidedTaskContent.tasks(for: lessonID)
    }
    
    func isCompleted(_ taskID: String) -> Bool {
        progress.completedTaskIDs.contains(taskID)
    }
    
    func completionProgress(for lessonID: String) -> Double {
        let lessonTasks = tasks(for: lessonID)
        guard !lessonTasks.isEmpty else { return 1 }
        let completed = lessonTasks.filter { isCompleted($0.id) }.count
        return Double(completed) / Double(lessonTasks.count)
    }
    
    func allTasksCompleted(for lessonID: String) -> Bool {
        let lessonTasks = tasks(for: lessonID)
        guard !lessonTasks.isEmpty else { return true }
        return lessonTasks.allSatisfy { isCompleted($0.id) }
    }
    
    func requiredTasksCompleted(for lessonID: String) -> Bool {
        let required = tasks(for: lessonID).filter { $0.isRequired }
        guard !required.isEmpty else { return true }
        return required.allSatisfy { isCompleted($0.id) }
    }
    
    var totalCompleted: Int { progress.completedTaskIDs.count }
    var totalXP: Int { progress.totalXP }
    
    // MARK: - 完成检查（由外部调用）
    
    func checkCompletion(taskID: String) -> Bool {
        guard let task = GuidedTaskContent.task(id: taskID),
              !isCompleted(taskID) else { return false }
        
        let met = checkRequirements(task.requirements, taskID: taskID)
        if met {
            markCompleted(taskID: taskID, xp: task.rewardXP)
        }
        return met
    }
    
    func checkAllTasks() -> [String] {
        var newlyCompleted: [String] = []
        for task in GuidedTaskContent.tasks {
            if !isCompleted(task.id) && checkRequirements(task.requirements, taskID: task.id) {
                markCompleted(taskID: task.id, xp: task.rewardXP)
                newlyCompleted.append(task.id)
            }
        }
        return newlyCompleted
    }
    
    private func checkRequirements(_ reqs: [TaskRequirement], taskID: String) -> Bool {
        for req in reqs {
            let current = currentValue(for: req.metric, taskID: taskID)
            switch req.comparison {
            case .eq:
                if current != req.target { return false }
            case .gte:
                if current < req.target { return false }
            case .lte:
                if current > req.target { return false }
            }
        }
        return true
    }
    
    // MARK: - 从虚拟引擎获取指标值
    
    private func currentValue(for metric: String, taskID: String) -> Double {
        switch metric {
        case "tradeCount":
            return Double(engine?.portfolio.totalTrades ?? 0)
        case "shortTradeCount":
            return Double(engine?.tradeHistory.filter { !$0.isBuy }.count ?? 0)
        case "marketOrderCount":
            return Double(engine?.tradeHistory.filter { $0.isMarket }.count ?? 0)
        case "limitOrderCount":
            return Double(engine?.tradeHistory.filter { !$0.isMarket }.count ?? 0)
        case "leverageMin":
            // Prefer live engine positions; fall back to recorded ticket leverage.
            let fromPositions = engine?.positions.map { $0.leverage }.max() ?? 0
            let fromHistory = engine?.tradeHistory.map { $0.leverage }.max() ?? 0
            let fromProgress = progress.taskProgress["leverageMin"] ?? 0
            return max(fromPositions, fromHistory, fromProgress)
        case "viewMarginUsage", "viewLiquidationPrice", "viewFundingRate",
             "viewOrderBook", "switchMarketType", "compareMarkSpot",
             "identifyPerpVsDelivery", "fundingQuizCorrect", "positionQuizCorrect",
             "expectancyQuizCorrect", "fomoQuizCorrect", "readTermIDs",
             "tradeJournalEntry", "consecutiveStudyDays",
             "usedMarginModeCross", "usedMarginModeIsolated", "bothMarginModesUsed":
            // UI-driven metrics are stored under the metric key (not taskID).
            return progress.taskProgress[metric] ?? 0
        case "fundingSettlementsExperienced":
            let paidFunding = (engine?.portfolio.totalFundingPaid ?? 0) > 0
            let receivedFunding = (engine?.portfolio.totalFundingReceived ?? 0) > 0
            return Double(paidFunding || receivedFunding ? 1 : 0)
        case "avoidLiquidationStreak":
            // Derived from engine: count of consecutive trades since last liquidation
            guard let history = engine?.tradeHistory, !history.isEmpty else { return 0 }
            var streak = 0
            for trade in history.reversed() {
                if trade.isLiquidated { break }
                streak += 1
            }
            return Double(streak)
        case "pyramidAddCount":
            return progress.taskProgress["pyramidAddCount"] ?? 0
        case "riskRewardRatioMin":
            return progress.taskProgress["riskRewardRatioMin"] ?? 0
        case "profitableCloseCount":
            return Double(engine?.portfolio.winCount ?? 0)
        case "stopLossSetCount":
            return progress.taskProgress["stopLossSetCount"] ?? 0
        case "stopLossTriggeredCount":
            return progress.taskProgress["stopLossTriggeredCount"] ?? 0
        case "takeProfitSetCount":
            return progress.taskProgress["takeProfitSetCount"] ?? 0
        case "planEntryExecuted", "planStopLossSet", "planTakeProfitSet":
            return progress.taskProgress[metric] ?? 0
        case "disciplineStopLossExecuted":
            return progress.taskProgress["disciplineStopLossExecuted"] ?? 0
        default:
            return progress.taskProgress[metric] ?? progress.taskProgress[taskID] ?? 0
        }
    }
    
    // MARK: - 标记完成
    
    private func markCompleted(taskID: String, xp: Int) {
        progress.completedTaskIDs.insert(taskID)
        progress.taskCompletionDates[taskID] = Date()
        progress.totalXP += xp
        progress.taskProgress[taskID] = 100
        save()
        refreshActiveTasks()
    }
    
    // MARK: - 手动更新进度（由 UI 调用）
    
    func recordProgress(metric: String, value: Double) {
        progress.taskProgress[metric] = value
        // 触发检查
        _ = checkAllTasks()
        save()
    }
    
    func incrementProgress(metric: String, by: Double = 1) {
        let current = progress.taskProgress[metric] ?? 0
        progress.taskProgress[metric] = current + by
        _ = checkAllTasks()
        save()
    }
    
    // MARK: - 活跃任务
    
    func refreshActiveTasks() {
        // 返回最近 5 个未完成的任务
        let incomplete = GuidedTaskContent.tasks.filter { !isCompleted($0.id) }
        activeTaskIDs = Array(incomplete.prefix(5).map { $0.id })
    }
    
    // MARK: - 持久化
    
    private func save() {
        if let data = try? JSONEncoder().encode(progress) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
