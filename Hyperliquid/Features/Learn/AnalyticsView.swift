//
//  AnalyticsView.swift
//  HyperExchange
//
//  学习分析 UI：学习时长、进度雷达、交易表现、知识薄弱点。
//

import SwiftUI

struct AnalyticsView: View {
    @EnvironmentObject private var store: AnalyticsStore
    @EnvironmentObject private var progressStore: LearnProgressStore
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @EnvironmentObject private var engine: VirtualTradingEngine
    @State private var selectedTimeRange: TimeRange = .week

    enum TimeRange: String, CaseIterable {
        case week = "近7天"
        case month = "近30天"
        case all = "全部"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: HLSpacing.md) {
                    timeRangePicker
                    studyTimeSection
                    progressRadar
                    tradePerformance
                    riskProfile
                    weakTopics
                    strongTopics
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("学习分析")
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                store.syncWithEngine(engine)
            }
        }
    }

    private var timeRangePicker: some View {
        HStack(spacing: HLSpacing.sm) {
            ForEach(TimeRange.allCases, id: \.self) { range in
                Button {
                    selectedTimeRange = range
                } label: {
                    Text(range.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(selectedTimeRange == range ? HLColor.background : HLColor.textPrimary)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            selectedTimeRange == range ? HLColor.mint : HLColor.surfaceElevated,
                            in: RoundedRectangle(cornerRadius: HLRadius.sm)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var studyTimeSection: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("学习时长")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                        Text("\(formatMinutes(studyMinutesForRange()))")
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundStyle(HLColor.mint)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("连续学习")
                            .font(.system(size: 12))
                            .foregroundStyle(HLColor.textTertiary)
                        Text("\(store.studyStreakDays()) 天")
                            .font(.system(size: 18, weight: .semibold, design: .monospaced))
                            .foregroundStyle(HLColor.mint)
                    }
                }

                // Simple bar chart for daily study
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(dailyStudyData(), id: \.day) { day in
                        VStack(spacing: 2) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(day.minutes > 0 ? HLColor.mint : HLColor.surfaceElevated)
                                .frame(height: max(4, CGFloat(day.minutes) * 2))
                            Text(day.label)
                                .font(.system(size: 9))
                                .foregroundStyle(HLColor.textTertiary)
                        }
                    }
                }
                .frame(height: 60)
            }
            .padding(HLSpacing.md)
        }
    }

    private var progressRadar: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                Text("课程进度")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)

                ForEach(LearnTrack.allCases) { track in
                    let trackLessons = LearnCurriculum.lessons(in: track)
                    let completed = trackLessons.filter { progressStore.isCompleted($0.id) }.count
                    let total = trackLessons.count
                    let progress = total > 0 ? Double(completed) / Double(total) : 0

                    HStack {
                        HStack(spacing: 4) {
                            Image(systemName: track.systemImage)
                                .foregroundStyle(Color(hex: track.color))
                                .font(.system(size: 14))
                            Text(track.title)
                                .font(.system(size: 14))
                                .foregroundStyle(HLColor.textPrimary)
                        }
                        Spacer()
                        Text("\(completed)/\(total)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(HLColor.textSecondary)
                    }
                    ProgressView(value: progress)
                        .tint(Color(hex: track.color))
                }
            }
            .padding(HLSpacing.md)
        }
    }

    private var tradePerformance: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                Text("虚拟交易表现")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)

                HStack(spacing: HLSpacing.md) {
                    MetricBox(title: "总交易", value: "\(engine.portfolio.totalTrades)", color: HLColor.mint)
                    MetricBox(title: "胜率", value: "\(Int(engine.winRate * 100))%", color: HLColor.mint)
                    MetricBox(title: "总盈亏", value: "\(engine.portfolio.totalPnL >= 0 ? "+" : "")\(formatNum(engine.portfolio.totalPnL))", color: engine.portfolio.totalPnL >= 0 ? HLColor.up : HLColor.down)
                }

                HStack(spacing: HLSpacing.md) {
                    MetricBox(title: "最大回撤", value: "\(formatNum(engine.portfolio.maxDrawdownPercent))%", color: HLColor.warning)
                    MetricBox(title: "强平次数", value: "\(engine.portfolio.liquidationCount)", color: engine.portfolio.liquidationCount > 0 ? HLColor.down : HLColor.textTertiary)
                    MetricBox(title: "最高杠杆", value: "\(formatNum(engine.portfolio.maxLeverageUsed))x", color: HLColor.mint)
                }
            }
            .padding(HLSpacing.md)
        }
    }

    private var riskProfile: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                Text("风险画像")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)

                HStack {
                    Text("保守指数")
                        .font(.system(size: 14))
                        .foregroundStyle(HLColor.textSecondary)
                    Spacer()
                    Text("\(store.analytics.riskProfile.conservativeScore)/100")
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .foregroundStyle(conservativeColor(store.analytics.riskProfile.conservativeScore))
                }
                ProgressView(
                    value: Double(store.analytics.riskProfile.conservativeScore),
                    total: 100
                )
                .tint(conservativeColor(store.analytics.riskProfile.conservativeScore))

                if store.analytics.riskProfile.conservativeScore < 40 {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(HLColor.warning)
                        Text("交易风格偏激进，注意风险控制")
                            .font(.system(size: 12))
                            .foregroundStyle(HLColor.warning)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(HLSpacing.md)
        }
    }

    private var weakTopics: some View {
        Group {
            if !store.analytics.weakTopics.isEmpty {
                HLPanel {
                    VStack(alignment: .leading, spacing: HLSpacing.sm) {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(HLColor.warning)
                            Text("知识薄弱点")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(HLColor.warning)
                        }
                        ForEach(store.analytics.weakTopics, id: \.self) { topic in
                            let track = LearnTrack(rawValue: topic)
                            HStack {
                                Text(track?.title ?? topic)
                                    .font(.system(size: 14))
                                    .foregroundStyle(HLColor.textPrimary)
                                Spacer()
                                Text("\(Int((store.analytics.topicAccuracy[topic] ?? 0) * 100))%")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(HLColor.warning)
                            }
                        }
                    }
                    .padding(HLSpacing.md)
                }
            }
        }
    }

    private var strongTopics: some View {
        Group {
            if !store.analytics.strongTopics.isEmpty {
                HLPanel {
                    VStack(alignment: .leading, spacing: HLSpacing.sm) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(HLColor.mint)
                            Text("知识优势点")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(HLColor.mint)
                        }
                        ForEach(store.analytics.strongTopics, id: \.self) { topic in
                            let track = LearnTrack(rawValue: topic)
                            HStack {
                                Text(track?.title ?? topic)
                                    .font(.system(size: 14))
                                    .foregroundStyle(HLColor.textPrimary)
                                Spacer()
                                Text("\(Int((store.analytics.topicAccuracy[topic] ?? 0) * 100))%")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(HLColor.mint)
                            }
                        }
                    }
                    .padding(HLSpacing.md)
                }
            }
        }
    }

    // MARK: - Helpers

    private func studyMinutesForRange() -> Double {
        switch selectedTimeRange {
        case .week:  return store.weeklyStudyMinutes()
        case .month: return store.monthlyStudyMinutes()
        case .all:   return store.analytics.totalStudyMinutes
        }
    }

    private func dailyStudyData() -> [(day: String, label: String, minutes: Double)] {
        let calendar = Calendar.current
        let days = selectedTimeRange == .week ? 7 : 30
        var result: [(String, String, Double)] = []
        for i in (0..<days).reversed() {
            if let date = calendar.date(byAdding: .day, value: -i, to: Date()) {
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd"
                let key = formatter.string(from: date)
                formatter.dateFormat = i == 0 ? "今天" : (i == 1 ? "昨天" : "M/d")
                let label = formatter.string(from: date)
                let minutes = store.analytics.dailyStudyMinutes[key] ?? 0
                result.append((key, label, minutes))
            }
        }
        return result
    }

    private func formatMinutes(_ minutes: Double) -> String {
        if minutes < 60 {
            return "\(Int(minutes)) 分钟"
        }
        return String(format: "%.1f 小时", minutes / 60)
    }

    private func formatNum(_ v: Double) -> String {
        v.formatted(.number.precision(.fractionLength(2)))
    }

    private func conservativeColor(_ score: Int) -> Color {
        if score < 30 { return HLColor.down }
        if score < 50 { return HLColor.warning }
        if score < 70 { return HLColor.mint }
        return Color(hex: "00D4AA")
    }
}

// MARK: - Metric Box

struct MetricBox: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(HLColor.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}
