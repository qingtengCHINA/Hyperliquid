//
//  TasksView.swift
//  HyperExchange
//
//  引导式练习任务中心 UI：活跃任务、已完成任务、任务详情。
//

import SwiftUI

struct TasksView: View {
    @StateObject private var store: GuidedTaskStore
    @EnvironmentObject private var progressStore: LearnProgressStore
    @State private var selectedFilter: TaskFilter = .active

    init(engine: VirtualTradingEngine? = nil) {
        _store = StateObject(wrappedValue: GuidedTaskStore(engine: engine))
    }

    enum TaskFilter: String, CaseIterable {
        case active = "进行中"
        case completed = "已完成"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: HLSpacing.md) {
                    statsHeader
                    filterPicker
                    taskList
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("练习任务")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var statsHeader: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("任务进度")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                        Text("\(store.totalCompleted) / \(GuidedTaskContent.tasks.count) 完成")
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(HLColor.textSecondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("XP")
                            .font(.system(size: 12))
                            .foregroundStyle(HLColor.textTertiary)
                        Text("\(store.totalXP)")
                            .font(.system(size: 18, weight: .semibold, design: .monospaced))
                            .foregroundStyle(HLColor.mint)
                    }
                }
                ProgressView(
                    value: Double(store.totalCompleted),
                    total: Double(GuidedTaskContent.tasks.count)
                )
                .tint(HLColor.mint)
            }
            .padding(HLSpacing.md)
        }
    }

    private var filterPicker: some View {
        HStack(spacing: HLSpacing.sm) {
            ForEach(TaskFilter.allCases, id: \.self) { filter in
                Button {
                    selectedFilter = filter
                } label: {
                    Text(filter.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(selectedFilter == filter ? HLColor.background : HLColor.textPrimary)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            selectedFilter == filter ? HLColor.mint : HLColor.surfaceElevated,
                            in: RoundedRectangle(cornerRadius: HLRadius.sm)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var taskList: some View {
        let tasks = selectedFilter == .active
            ? GuidedTaskContent.tasks.filter { !store.isCompleted($0.id) }
            : GuidedTaskContent.tasks.filter { store.isCompleted($0.id) }

        return VStack(spacing: HLSpacing.sm) {
            if tasks.isEmpty {
                HLEmptyState(
                    systemImage: "checkmark.circle.fill",
                    title: selectedFilter == .active ? "暂无进行中的任务" : "还没有完成的任务",
                    message: selectedFilter == .active ? "去学习课程获取新任务" : "去完成任务吧"
                )
            } else {
                ForEach(tasks) { task in
                    TaskCard(task: task, store: store)
                }
            }
        }
    }
}

// MARK: - Task Card

struct TaskCard: View {
    let task: GuidedTask
    @ObservedObject var store: GuidedTaskStore

    var body: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    HStack(spacing: 4) {
                        Image(systemName: store.isCompleted(task.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(store.isCompleted(task.id) ? HLColor.mint : HLColor.textTertiary)
                        Text(task.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                    }
                    Spacer()
                    Text("+\(task.rewardXP) XP")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(HLColor.mint)
                }

                Text(task.description)
                    .font(.system(size: 14))
                    .foregroundStyle(HLColor.textSecondary)

                if task.isRequired {
                    Text("必修")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(HLColor.warning)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(HLColor.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: HLRadius.sm))
                }

                if let hint = task.hint, !store.isCompleted(task.id) {
                    HStack(alignment: .top, spacing: 4) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(HLColor.mint)
                            .font(.system(size: 12))
                        Text("提示: \(hint)")
                            .font(.system(size: 12))
                            .foregroundStyle(HLColor.textTertiary)
                    }
                }

                // Progress indicator
                if !store.isCompleted(task.id) {
                    HStack {
                        Text(task.taskType.title)
                            .font(.system(size: 11))
                            .foregroundStyle(HLColor.textTertiary)
                        Spacer()
                    }
                }
            }
            .padding(HLSpacing.md)
        }
    }
}
