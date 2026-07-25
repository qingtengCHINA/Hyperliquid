//
//  LearnView.swift
//  HyperExchange
//

import SwiftUI

struct LearnView: View {
    @EnvironmentObject private var progressStore: LearnProgressStore
    @State private var selectedTrack: LearnTrack = .basics

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HLSpacing.md) {
                    progressHeader
                    continueLearningCard
                    quickAccessGrid
                    trackPicker
                    lessonList
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("学习")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var progressHeader: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    Image(systemName: "graduationcap.fill")
                        .foregroundStyle(HLColor.mint)
                    Text("HyperExchange 交易学堂")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(HLColor.textPrimary)
                }
                Text("零成本跟真实行情学合约、现货与传统资产。每课 3–5 分钟，含小测验。")
                    .font(.system(size: 14))
                    .foregroundStyle(HLColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                ProgressView(value: progressStore.completionFraction)
                    .tint(HLColor.mint)

                HLMetricRow(
                    title: "已完成",
                    value: "\(progressStore.progress.completedCount) / \(LearnCurriculum.lessons.count) 课"
                )
            }
            .padding(HLSpacing.md)
        }
    }

    private var trackPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: HLSpacing.sm) {
                ForEach(LearnTrack.allCases) { track in
                    Button {
                        selectedTrack = track
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(track.title, systemImage: track.systemImage)
                                .font(.system(size: 14, weight: .semibold))
                            Text(track.subtitle)
                                .font(.system(size: 11))
                                .foregroundStyle(HLColor.textTertiary)
                                .lineLimit(2)
                        }
                        .foregroundStyle(selectedTrack == track ? HLColor.background : HLColor.textPrimary)
                        .padding(HLSpacing.sm)
                        .frame(width: 148, alignment: .leading)
                        .background(
                            selectedTrack == track ? Color(hex: track.color) : HLColor.surfaceElevated,
                            in: RoundedRectangle(cornerRadius: HLRadius.sm)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: HLRadius.sm)
                                .stroke(HLColor.separator, lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var lessonList: some View {
        VStack(spacing: HLSpacing.sm) {
            ForEach(LearnCurriculum.lessons(in: selectedTrack)) { lesson in
                NavigationLink {
                    LearnLessonDetailView(lesson: lesson)
                } label: {
                    lessonRow(lesson)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func lessonRow(_ lesson: LearnLesson) -> some View {
        HStack(spacing: HLSpacing.sm) {
            Image(systemName: progressStore.isCompleted(lesson.id) ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(progressStore.isCompleted(lesson.id) ? HLColor.mint : HLColor.textTertiary)

            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text(lesson.summary)
                    .font(.system(size: 13))
                    .foregroundStyle(HLColor.textSecondary)
                    .lineLimit(2)
                Text("\(lesson.durationMinutes) 分钟 · \(lesson.sectionCount) 节")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(HLColor.textTertiary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(HLColor.textTertiary)
        }
        .padding(HLSpacing.md)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.md).stroke(HLColor.separator, lineWidth: 1)
        }
    }
}


private extension LearnView {
    var quickAccessGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: HLSpacing.sm) {
            NavigationLink { DictionaryView() } label: {
                QuickAccessCard(
                    icon: "text.book.closed.fill",
                    title: "术语词典",
                    subtitle: "\(DictionaryContent.terms.count) 个术语",
                    color: "3B82F6"
                )
            }
            .buttonStyle(.plain)
            
            NavigationLink { TasksView() } label: {
                QuickAccessCard(
                    icon: "checklist",
                    title: "练习任务",
                    subtitle: "\(GuidedTaskContent.tasks.count) 个任务",
                    color: "F59E0B"
                )
            }
            .buttonStyle(.plain)
            
            NavigationLink { BadgesView() } label: {
                QuickAccessCard(
                    icon: "medal.fill",
                    title: "成就徽章",
                    subtitle: "\(BadgeContent.badges.count) 枚徽章",
                    color: "8B5CF6"
                )
            }
            .buttonStyle(.plain)
            
            NavigationLink { AnalyticsView() } label: {
                QuickAccessCard(
                    icon: "chart.bar.fill",
                    title: "学习分析",
                    subtitle: "查看进度与表现",
                    color: "10B981"
                )
            }
            .buttonStyle(.plain)
        }
    }

    var continueLearningCard: some View {
        Group {
            if let lessonID = progressStore.progress.lastOpenedLessonID,
               let lesson = LearnCurriculum.lesson(id: lessonID) {
                NavigationLink {
                    LearnLessonDetailView(lesson: lesson)
                } label: {
                    HLPanel {
                        HStack(spacing: HLSpacing.sm) {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(HLColor.mint)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("继续学习")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(HLColor.textPrimary)
                                Text(lesson.title)
                                    .font(.system(size: 13))
                                    .foregroundStyle(HLColor.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(HLColor.textTertiary)
                        }
                        .padding(HLSpacing.md)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct QuickAccessCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: String

    var body: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 20))
                        .foregroundStyle(Color(hex: color))
                    Spacer()
                }
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(HLColor.textSecondary)
            }
            .padding(HLSpacing.md)
        }
        .overlay(
            RoundedRectangle(cornerRadius: HLRadius.md)
                .stroke(Color(hex: color).opacity(0.3), lineWidth: 1)
        )
    }
}
