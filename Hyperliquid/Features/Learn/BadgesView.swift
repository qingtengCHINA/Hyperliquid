//
//  BadgesView.swift
//  HyperExchange
//
//  徽章/成就系统 UI：徽章墙、分类展示、解锁状态、新解锁动画。
//

import SwiftUI

struct BadgesView: View {
    @EnvironmentObject private var store: BadgeStore
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @EnvironmentObject private var progressStore: LearnProgressStore
    @EnvironmentObject private var engine: VirtualTradingEngine
    @State private var selectedCategory: BadgeCategory? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: HLSpacing.md) {
                    statsHeader
                    categoryFilter
                    newUnlocksBanner
                    badgeGrid
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("成就徽章")
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                checkUnlocks()
            }
        }
    }

    private func checkUnlocks() {
        let new = store.checkAllUnlocks(
            lessonProgress: progressStore.progress,
            taskProgress: taskStore.progress,
            engine: engine
        )
        if !new.isEmpty {
            // New badges unlocked - hasNewUnlocks already set by store
        }
    }

    private var statsHeader: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("已解锁")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                        Text("\(store.totalUnlocked) / \(store.totalBadges)")
                            .font(.system(size: 18, weight: .bold, design: .monospaced))
                            .foregroundStyle(HLColor.mint)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(BadgeTier.allCases, id: \.self) { tier in
                            let count = store.unlockedBadges(in: .learning).filter { $0.tier == tier }.count +
                                        store.unlockedBadges(in: .trading).filter { $0.tier == tier }.count +
                                        store.unlockedBadges(in: .risk).filter { $0.tier == tier }.count +
                                        store.unlockedBadges(in: .mastery).filter { $0.tier == tier }.count +
                                        store.unlockedBadges(in: .special).filter { $0.tier == tier }.count
                            HStack(spacing: 2) {
                                Circle()
                                    .fill(tierColor(tier))
                                    .frame(width: 8, height: 8)
                                Text("\(count)")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(HLColor.textSecondary)
                            }
                        }
                    }
                }
                ProgressView(
                    value: Double(store.totalUnlocked),
                    total: Double(store.totalBadges)
                )
                .tint(HLColor.mint)
            }
            .padding(HLSpacing.md)
        }
    }

    private var categoryFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HLSpacing.sm) {
                FilterChip(
                    title: "全部",
                    isSelected: selectedCategory == nil,
                    action: { selectedCategory = nil }
                )
                ForEach(BadgeCategory.allCases) { category in
                    let progress = store.categoryProgress(category)
                    FilterChip(
                        title: "\(category.title) (\(Int(progress * 100))%)",
                        isSelected: selectedCategory == category,
                        action: { selectedCategory = category }
                    )
                }
            }
        }
    }

    private var newUnlocksBanner: some View {
        Group {
            if store.hasNewUnlocks {
                HLPanel {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundStyle(HLColor.mint)
                            .font(.system(size: 20))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("新徽章解锁！")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(HLColor.mint)
                            Text("\(store.newUnlocks.count) 个新成就")
                                .font(.system(size: 13))
                                .foregroundStyle(HLColor.textSecondary)
                        }
                        Spacer()
                        Button("查看") {
                            store.clearNewUnlocks()
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(HLColor.mint)
                    }
                    .padding(HLSpacing.md)
                }
            }
        }
    }

    private var badgeGrid: some View {
        let badges = selectedCategory == nil
            ? BadgeContent.badges
            : BadgeContent.badges(in: selectedCategory!)

        return LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: HLSpacing.sm) {
            ForEach(badges) { badge in
                BadgeCard(badge: badge, store: store)
            }
        }
    }

    private func tierColor(_ tier: BadgeTier) -> Color {
        switch tier {
        case .bronze:  return Color(hex: "CD7F32")
        case .silver:  return Color(hex: "C0C0C0")
        case .gold:    return Color(hex: "FFD700")
        case .diamond: return Color(hex: "B9F2FF")
        }
    }
}

// MARK: - Badge Card

struct BadgeCard: View {
    let badge: Badge
    @ObservedObject var store: BadgeStore
    @State private var showDetail = false

    var body: some View {
        Button {
            showDetail = true
        } label: {
            HLPanel {
                VStack(spacing: HLSpacing.sm) {
                    ZStack {
                        Circle()
                            .fill(store.isUnlocked(badge.id) ? Color(hex: badge.colorHex).opacity(0.2) : HLColor.surfaceElevated)
                            .frame(width: 56, height: 56)
                        Image(systemName: badge.systemImage)
                            .font(.system(size: 24))
                            .foregroundStyle(store.isUnlocked(badge.id) ? Color(hex: badge.colorHex) : HLColor.textTertiary.opacity(0.5))
                    }

                    Text(badge.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(store.isUnlocked(badge.id) ? HLColor.textPrimary : HLColor.textTertiary)
                        .lineLimit(1)

                    Text(badge.description)
                        .font(.system(size: 11))
                        .foregroundStyle(store.isUnlocked(badge.id) ? HLColor.textSecondary : HLColor.textTertiary.opacity(0.7))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 4) {
                        Circle()
                            .fill(tierColor(badge.tier))
                            .frame(width: 8, height: 8)
                        Text(badge.tier.title)
                            .font(.system(size: 11))
                            .foregroundStyle(HLColor.textTertiary)
                    }
                }
                .padding(HLSpacing.md)
                .frame(height: 160)
            }
            .overlay(
                RoundedRectangle(cornerRadius: HLRadius.md)
                    .stroke(store.isUnlocked(badge.id) ? Color(hex: badge.colorHex).opacity(0.5) : HLColor.separator, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showDetail) {
            BadgeDetailView(badge: badge, store: store)
        }
    }

    private func tierColor(_ tier: BadgeTier) -> Color {
        switch tier {
        case .bronze:  return Color(hex: "CD7F32")
        case .silver:  return Color(hex: "C0C0C0")
        case .gold:    return Color(hex: "FFD700")
        case .diamond: return Color(hex: "B9F2FF")
        }
    }
}

// MARK: - Badge Detail

struct BadgeDetailView: View {
    let badge: Badge
    @ObservedObject var store: BadgeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: HLSpacing.md) {
                    ZStack {
                        Circle()
                            .fill(store.isUnlocked(badge.id) ? Color(hex: badge.colorHex).opacity(0.2) : HLColor.surfaceElevated)
                            .frame(width: 100, height: 100)
                        Image(systemName: badge.systemImage)
                            .font(.system(size: 48))
                            .foregroundStyle(store.isUnlocked(badge.id) ? Color(hex: badge.colorHex) : HLColor.textTertiary.opacity(0.5))
                    }

                    Text(badge.name)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(HLColor.textPrimary)

                    Text(badge.description)
                        .font(.system(size: 15))
                        .foregroundStyle(HLColor.textSecondary)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 8) {
                        Circle()
                            .fill(tierColor(badge.tier))
                            .frame(width: 12, height: 12)
                        Text("\(badge.tier.title) 徽章")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(HLColor.textPrimary)
                    }

                    if let date = store.unlockDate(badge.id) {
                        Text("解锁于 \(date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.system(size: 12))
                            .foregroundStyle(HLColor.textTertiary)
                    }

                    if !store.isUnlocked(badge.id) {
                        HLPanel {
                            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                                Text("解锁条件")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(HLColor.mint)
                                Text(unlockConditionDescription(badge.unlockCondition))
                                    .font(.system(size: 14))
                                    .foregroundStyle(HLColor.textSecondary)
                            }
                            .padding(HLSpacing.md)
                        }
                    }
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("徽章详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(HLColor.mint)
                }
            }
        }
    }

    private func tierColor(_ tier: BadgeTier) -> Color {
        switch tier {
        case .bronze:  return Color(hex: "CD7F32")
        case .silver:  return Color(hex: "C0C0C0")
        case .gold:    return Color(hex: "FFD700")
        case .diamond: return Color(hex: "B9F2FF")
        }
    }

    private func unlockConditionDescription(_ condition: UnlockCondition) -> String {
        switch condition {
        case .lessonsCompleted(let count):
            return "完成 \(count) 门课程"
        case .tradesCompleted(let count):
            return "完成 \(count) 笔虚拟交易"
        case .winRatePercent(let rate):
            return "胜率达到 \(Int(rate * 100))%"
        case .avoidLiquidationStreak(let streak):
            return "连续 \(streak) 笔交易不被强平"
        case .riskRewardRatioMet(let ratio):
            return "完成一笔风险收益比 1:\(Int(ratio)) 的交易"
        case .quizAverageScore(let score):
            return "测验平均分达到 \(score) 分"
        case .allLessonsInTrack(let track):
            return "完成全部「\(track.title)」课程"
        case .allBadgesInCategory(let category):
            return "获得「\(category.title)」类别全部铜徽章"
        case .tasksCompleted(let count):
            return "完成 \(count) 个引导任务"
        case .special(let id):
            switch id {
            case "first_profit": return "实现第一笔盈利"
            case "10_profits": return "累计 10 笔盈利交易"
            case "first_liquidation": return "经历一次强平（学费）"
            case "leverage_5x": return "使用 5x 以上杠杆"
            case "leverage_20x": return "使用 20x 以上杠杆"
            case "10_stop_losses": return "在 10 笔交易中使用止损"
            case "read_10_terms": return "阅读 10 个术语"
            case "read_all_terms": return "阅读全部术语"
            case "1000_xp": return "累计获得 1000 XP"
            case "5000_xp": return "累计获得 5000 XP"
            case "all_silver": return "获得所有银徽章"
            case "all_gold": return "获得所有金徽章"
            default: return "特殊条件: \(id)"
            }
        }
    }
}

// MARK: - Color Hex Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
