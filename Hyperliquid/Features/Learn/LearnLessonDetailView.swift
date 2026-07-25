//
//  LearnLessonDetailView.swift
//  HyperExchange
//

import SwiftUI

struct LearnLessonDetailView: View {
    @EnvironmentObject private var progressStore: LearnProgressStore
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @EnvironmentObject private var badgeStore: BadgeStore
    @EnvironmentObject private var analyticsStore: AnalyticsStore
    @EnvironmentObject private var dictionaryStore: DictionaryStore
    @EnvironmentObject private var engine: VirtualTradingEngine
    @Environment(\.appChromeActions) private var chromeActions
    @Environment(\.dismiss) private var dismiss
    let lesson: LearnLesson

    @State private var quizSelections: [String: Int] = [:]
    @State private var quizSubmitted = false
    @State private var studyStartTime: Date?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HLSpacing.md) {
                header
                difficultyBadge
                ForEach(lesson.sections) { section in
                    sectionCard(section)
                }
                if !lesson.termIDs.isEmpty {
                    relatedTermsCard
                }
                if !GuidedTaskContent.tasks(for: lesson.id).isEmpty {
                    tasksCard
                }
                if !lesson.quiz.isEmpty {
                    quizCard
                }
                if let tab = lesson.relatedTab {
                    relatedAction(tab)
                }
                HLPrimaryButton(
                    title: "标记为已学完",
                    color: HLColor.mint,
                    action: {
                        progressStore.markCompleted(lesson.id)
                        taskStore.checkAllTasks()
                        badgeStore.checkAllUnlocks(
                            lessonProgress: progressStore.progress,
                            taskProgress: taskStore.progress,
                            engine: engine
                        )
                    }
                )
            }
            .padding(HLSpacing.md)
        }
        .scrollIndicators(.hidden)
        .background(HLColor.background)
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            progressStore.markOpened(lesson.id)
            studyStartTime = Date()
            // Feed study streak for consecutiveStudyDays task
            let streak = analyticsStore.studyStreakDays()
            taskStore.recordProgress(metric: "consecutiveStudyDays", value: Double(streak))
            // Check tasks on appear (catches engine-backed tasks that completed since last visit)
            taskStore.checkAllTasks()
        }
        .onDisappear {
            if let start = studyStartTime {
                analyticsStore.recordLessonStudy(lessonID: lesson.id, duration: Date().timeIntervalSince(start))
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: HLSpacing.xs) {
            Text(lesson.summary)
                .font(.system(size: 15))
                .foregroundStyle(HLColor.textSecondary)
            Text("\(lesson.durationMinutes) 分钟 · \(lesson.track.title)")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(HLColor.mint)
        }
    }

    private func sectionCard(_ section: LearnSection) -> some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                Text(section.heading)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text(section.body)
                    .font(.system(size: 15))
                    .foregroundStyle(HLColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let callout = section.callout {
                    HStack(alignment: .top, spacing: HLSpacing.sm) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(HLColor.mint)
                        Text(callout)
                            .font(.system(size: 14))
                            .foregroundStyle(HLColor.textPrimary)
                    }
                    .padding(HLSpacing.sm)
                    .background(HLColor.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: HLRadius.sm))
                }
                if let analogy = section.analogy {
                    Text("类比：\(analogy)")
                        .font(.system(size: 13))
                        .foregroundStyle(HLColor.textTertiary)
                        .italic()
                }
                if let demo = section.interactive {
                    interactiveDemoView(demo)
                }
            }
            .padding(HLSpacing.md)
        }
    }

    private var quizCard: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.md) {
                Text("小测验")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)

                ForEach(lesson.quiz) { item in
                    VStack(alignment: .leading, spacing: HLSpacing.sm) {
                        Text(item.question)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(HLColor.textPrimary)
                        ForEach(Array(item.options.enumerated()), id: \.offset) { index, option in
                            Button {
                                quizSelections[item.id] = index
                            } label: {
                                HStack {
                                    Image(systemName: quizSelections[item.id] == index ? "largecircle.fill.circle" : "circle")
                                        .foregroundStyle(HLColor.mint)
                                    Text(option)
                                        .foregroundStyle(HLColor.textPrimary)
                                    Spacer()
                                }
                                .padding(HLSpacing.sm)
                                .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                            }
                            .buttonStyle(.plain)
                        }
                        if quizSubmitted {
                            let selected = quizSelections[item.id]
                            let ok = selected == item.correctIndex
                            Text(ok ? "正确" : "再想想：\(item.explanation)")
                                .font(.system(size: 13))
                                .foregroundStyle(ok ? HLColor.up : HLColor.warning)
                        }
                    }
                }

                Button("提交答案") {
                    quizSubmitted = true
                    let correct = lesson.quiz.filter { quizSelections[$0.id] == $0.correctIndex }.count
                    let mistakes = lesson.quiz.filter { quizSelections[$0.id] != $0.correctIndex }.map { $0.id }
                    progressStore.recordQuizScore(lessonID: lesson.id, correct: correct, total: lesson.quiz.count)

                    // Push quiz result to analytics so weak/strong topics populate
                    let result = QuizResult(
                        score: Int((Double(correct) / Double(lesson.quiz.count)) * 100),
                        totalQuestions: lesson.quiz.count,
                        date: Date(),
                        mistakes: mistakes
                    )
                    analyticsStore.record(.quizCompleted(lessonID: lesson.id, result: result))

                    // Feed quiz-based task metrics when perfect score
                    if correct == lesson.quiz.count {
                        let metric = Self.quizMetricForLesson(lesson.id)
                        if let metric {
                            taskStore.recordProgress(metric: metric, value: 1)
                        }
                    }

                    // Re-check tasks + badges after quiz
                    taskStore.checkAllTasks()
                    badgeStore.checkAllUnlocks(
                        lessonProgress: progressStore.progress,
                        taskProgress: taskStore.progress,
                        engine: engine
                    )
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(HLColor.mint)
            }
            .padding(HLSpacing.md)
        }
    }

    private func relatedAction(_ tab: LearnRelatedTab) -> some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                Text("去练一练")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text(relatedHint(tab))
                    .font(.system(size: 14))
                    .foregroundStyle(HLColor.textSecondary)
                Button(relatedButtonTitle(tab)) {
                    chromeActions.selectTab(tab.rootTab)
                    dismiss()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(HLColor.mint)
            }
            .padding(HLSpacing.md)
        }
    }

    private func relatedHint(_ tab: LearnRelatedTab) -> String {
        switch tab {
        case .markets: return "切换到底部「市场」Tab，选一支交易对观察行情。"
        case .trade: return "切换到「交易」Tab，用虚拟余额试一单（建议小数量）。"
        case .portfolio: return "切换到「账户」Tab，查看盈亏与交易历史。"
        case .learn: return "回到「学习」Tab，继续学习下一课或查阅术语。"
        }
    }

    private func relatedButtonTitle(_ tab: LearnRelatedTab) -> String {
        switch tab {
        case .markets: return "去市场页"
        case .trade: return "去交易页"
        case .portfolio: return "去账户页"
        case .learn: return "回学习页"
        }
    }

    private var difficultyBadge: some View {
        HStack(spacing: 8) {
            Text(lesson.difficulty.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(difficultyColor(lesson.difficulty))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(difficultyColor(lesson.difficulty).opacity(0.12), in: RoundedRectangle(cornerRadius: HLRadius.sm))

            Text(lesson.track.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color(hex: lesson.track.color))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(hex: lesson.track.color).opacity(0.12), in: RoundedRectangle(cornerRadius: HLRadius.sm))

            if !GuidedTaskContent.tasks(for: lesson.id).isEmpty {
                let completed = GuidedTaskContent.tasks(for: lesson.id).filter { taskStore.isCompleted($0.id) }.count
                let total = GuidedTaskContent.tasks(for: lesson.id).count
                Text("任务 \(completed)/\(total)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(HLColor.mint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(HLColor.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: HLRadius.sm))
            }
        }
    }

    private func difficultyColor(_ difficulty: LessonDifficulty) -> Color {
        switch difficulty {
        case .beginner:     return HLColor.mint
        case .intermediate: return HLColor.warning
        case .advanced:     return HLColor.down
        }
    }

    private var relatedTermsCard: some View {
        let terms = lesson.termIDs.compactMap { DictionaryContent.term(id: $0) }
        guard !terms.isEmpty else { return AnyView(EmptyView()) }
        return AnyView(
            HLPanel {
                VStack(alignment: .leading, spacing: HLSpacing.sm) {
                    HStack(spacing: 4) {
                        Image(systemName: "text.book.closed.fill")
                            .foregroundStyle(HLColor.mint)
                        Text("关联术语")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                    }
                    ForEach(terms) { term in
                        NavigationLink {
                            TermDetailView(term: term, store: dictionaryStore)
                        } label: {
                            HStack {
                                Text(term.term)
                                    .font(.system(size: 14))
                                    .foregroundStyle(HLColor.textPrimary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12))
                                    .foregroundStyle(HLColor.textTertiary)
                            }
                            .padding(HLSpacing.sm)
                            .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(HLSpacing.md)
            }
        )
    }

    private var tasksCard: some View {
        let tasks = GuidedTaskContent.tasks(for: lesson.id)
        return HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack(spacing: 4) {
                    Image(systemName: "checklist")
                        .foregroundStyle(HLColor.mint)
                    Text("引导任务")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(HLColor.textPrimary)
                }
                ForEach(tasks) { task in
                    HStack {
                        Image(systemName: taskStore.isCompleted(task.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(taskStore.isCompleted(task.id) ? HLColor.mint : HLColor.textTertiary)
                            .font(.system(size: 16))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.title)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(HLColor.textPrimary)
                            Text(task.description)
                                .font(.system(size: 12))
                                .foregroundStyle(HLColor.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("+\(task.rewardXP) XP")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(HLColor.mint)
                    }
                    .padding(HLSpacing.sm)
                    .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                }
            }
            .padding(HLSpacing.md)
        }
    }

    // MARK: - Interactive Demo

    private func interactiveDemoView(_ demo: InteractiveDemo) -> some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            HStack(spacing: 4) {
                Image(systemName: "hand.tap.fill")
                    .foregroundStyle(HLColor.mint)
                Text(demo.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HLColor.mint)
            }
            Text(demo.description)
                .font(.system(size: 13))
                .foregroundStyle(HLColor.textSecondary)
            switch demo.demoType {
            case "leverageSlider":
                LeverageSliderDemo()
            case "riskRewardCalculator":
                RiskRewardDemo()
            default:
                // orderBookDepth and similar demos: nudge user into the live Markets tab.
                Button {
                    chromeActions.selectTab(.markets)
                    dismiss()
                } label: {
                    Label("去市场页观察实时订单簿", systemImage: "chart.bar")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(HLColor.mint)
                        .frame(maxWidth: .infinity)
                        .padding(HLSpacing.sm)
                        .background(HLColor.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: HLRadius.sm))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.sm))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.sm).stroke(HLColor.mint.opacity(0.3), lineWidth: 1)
        }
    }

    // MARK: - Helpers

    /// Maps lesson IDs to the quiz-based task metric they drive.
    static func quizMetricForLesson(_ lessonID: String) -> String? {
        switch lessonID {
        case "perps-funding":    return "fundingQuizCorrect"
        case "risk-position":    return "positionQuizCorrect"
        case "risk-riskreward":  return "expectancyQuizCorrect"
        case "psychology-fomo":  return "fomoQuizCorrect"
        default:                 return nil
        }
    }
}

private extension LearnRelatedTab {
    var rootTab: RootTab {
        switch self {
        case .markets: return .markets
        case .trade: return .trade
        case .portfolio: return .portfolio
        case .learn: return .learn
        }
    }
}
