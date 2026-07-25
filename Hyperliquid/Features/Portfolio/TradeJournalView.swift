//
//  TradeJournalView.swift
//  HyperExchange
//
//  Trade journal UI for psychology curriculum + guided task tradeJournalEntry.
//

import SwiftUI

struct TradeJournalView: View {
    @EnvironmentObject private var journalStore: TradeJournalStore
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @EnvironmentObject private var engine: VirtualTradingEngine
    @State private var showComposer = false

    var body: some View {
        ScrollView {
            VStack(spacing: HLSpacing.md) {
                headerCard
                if journalStore.entries.isEmpty {
                    HLEmptyState(
                        systemImage: "book.closed",
                        title: "还没有交易日志",
                        message: "记录决策、情绪与复盘，是专业交易者的习惯。完成一笔虚拟交易后写一条日志。"
                    )
                    .padding(.top, 40)
                } else {
                    ForEach(journalStore.entries) { entry in
                        journalCard(entry)
                    }
                }
            }
            .padding(HLSpacing.md)
        }
        .scrollIndicators(.hidden)
        .background(HLColor.background)
        .sheet(isPresented: $showComposer) {
            TradeJournalComposerView { entry in
                taskStore.recordProgress(metric: "tradeJournalEntry", value: Double(journalStore.count))
                taskStore.checkAllTasks()
                _ = entry
            }
        }
    }

    private var headerCard: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("交易日志")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                        Text("已记录 \(journalStore.count) 条")
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(HLColor.textSecondary)
                    }
                    Spacer()
                    Button {
                        showComposer = true
                    } label: {
                        Label("写日志", systemImage: "square.and.pencil")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(HLColor.background)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(HLColor.mint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Text("建议：入场理由、情绪状态、结果、下次改进。FOMO / 报复交易写清楚会进步更快。")
                    .font(.system(size: 12))
                    .foregroundStyle(HLColor.textTertiary)
            }
            .padding(HLSpacing.md)
        }
    }

    private func journalCard(_ entry: TradeJournalEntry) -> some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    Text(entry.coin)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(HLColor.textPrimary)
                    Text(entry.side)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(HLColor.mint)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(HLColor.mint.opacity(0.12), in: Capsule())
                    Spacer()
                    Text(entry.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 11))
                        .foregroundStyle(HLColor.textTertiary)
                }
                fieldRow(title: "情绪", value: entry.emotion)
                fieldRow(title: "决策", value: entry.decision)
                if !entry.outcome.isEmpty {
                    fieldRow(title: "结果", value: entry.outcome)
                }
                if !entry.lesson.isEmpty {
                    fieldRow(title: "复盘", value: entry.lesson)
                }
                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        journalStore.delete(id: entry.id)
                        taskStore.recordProgress(metric: "tradeJournalEntry", value: Double(journalStore.count))
                    } label: {
                        Text("删除")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(HLColor.down)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(HLSpacing.md)
        }
    }

    private func fieldRow(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(HLColor.textTertiary)
            Text(value)
                .font(.system(size: 14))
                .foregroundStyle(HLColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Composer

struct TradeJournalComposerView: View {
    @EnvironmentObject private var journalStore: TradeJournalStore
    @EnvironmentObject private var engine: VirtualTradingEngine
    @Environment(\.dismiss) private var dismiss

    var onSaved: (TradeJournalEntry) -> Void

    @State private var coin: String = "BTC"
    @State private var side: String = "多"
    @State private var emotion: String = "冷静"
    @State private var decision: String = ""
    @State private var outcome: String = ""
    @State private var lesson: String = ""

    private let sideOptions = ["多", "空", "平仓", "复盘"]
    private let emotionOptions = ["冷静", "FOMO", "焦虑", "贪婪", "报复交易", "犹豫"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HLSpacing.md) {
                    sectionLabel("交易对")
                    TextField("BTC / ETH …", text: $coin)
                        .textInputAutocapitalization(.characters)
                        .padding(HLSpacing.sm)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))

                    if let recent = engine.tradeHistory.first {
                        Button {
                            coin = recent.coin
                            side = recent.isBuy ? "多" : "空"
                        } label: {
                            Text("填入最近成交：\(recent.coin) \(recent.isBuy ? "买入" : "卖出")")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(HLColor.mint)
                        }
                        .buttonStyle(.plain)
                    }

                    sectionLabel("方向")
                    chipRow(options: sideOptions, selection: $side)

                    sectionLabel("情绪")
                    chipRow(options: emotionOptions, selection: $emotion)

                    sectionLabel("决策理由 *")
                    TextField("为什么开/平仓？依据是什么？", text: $decision, axis: .vertical)
                        .lineLimit(3...6)
                        .padding(HLSpacing.sm)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))

                    sectionLabel("结果")
                    TextField("盈亏 / 是否按计划执行", text: $outcome, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(HLSpacing.sm)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))

                    sectionLabel("下次改进")
                    TextField("如果重来会怎么做？", text: $lesson, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(HLSpacing.sm)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))

                    Button {
                        guard !decision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                        let entry = journalStore.add(
                            coin: coin,
                            side: side,
                            emotion: emotion,
                            decision: decision,
                            outcome: outcome,
                            lesson: lesson,
                            relatedTradeID: engine.tradeHistory.first?.id
                        )
                        onSaved(entry)
                        dismiss()
                    } label: {
                        Text("保存日志")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(HLColor.background)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(
                                decision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? HLColor.mint.opacity(0.35)
                                    : HLColor.mint,
                                in: RoundedRectangle(cornerRadius: HLRadius.sm)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(decision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("写交易日志")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(HLColor.mint)
                }
            }
            .dismissableKeyboardToolbar()
        }
        .preferredColorScheme(.dark)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(HLColor.textSecondary)
    }

    private func chipRow(options: [String], selection: Binding<String>) -> some View {
        FlowChips(options: options, selection: selection)
    }
}

/// Simple wrapping chip row without extra dependencies.
private struct FlowChips: View {
    let options: [String]
    @Binding var selection: String

    var body: some View {
        // LazyHGrid-like wrap via flexible rows of HStack is overkill; use simple wrap via Layout.
        // Fallback: horizontal scroll for compact composers.
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HLSpacing.sm) {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        Text(option)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(selection == option ? HLColor.background : HLColor.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                selection == option ? HLColor.mint : HLColor.surfaceElevated,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
