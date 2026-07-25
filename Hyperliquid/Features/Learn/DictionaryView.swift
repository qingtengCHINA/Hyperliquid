//
//  DictionaryView.swift
//  HyperExchange
//
//  术语词典 UI：搜索、分类筛选、术语卡片、关联课程。
//

import SwiftUI

struct DictionaryView: View {
    @EnvironmentObject private var store: DictionaryStore
    @EnvironmentObject private var progressStore: LearnProgressStore
    @EnvironmentObject private var taskStore: GuidedTaskStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: HLSpacing.md) {
                    searchBar
                    categoryFilter
                    statsHeader
                    termList
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("术语词典")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var searchBar: some View {
        HStack(spacing: HLSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(HLColor.textTertiary)
            TextField("搜索术语...", text: $store.searchQuery)
                .foregroundStyle(HLColor.textPrimary)
            if !store.searchQuery.isEmpty {
                Button {
                    store.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(HLColor.textTertiary)
                }
            }
        }
        .padding(HLSpacing.sm)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
        .overlay(
            RoundedRectangle(cornerRadius: HLRadius.md)
                .stroke(HLColor.separator, lineWidth: 1)
        )
    }

    private var categoryFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HLSpacing.sm) {
                FilterChip(
                    title: "全部",
                    isSelected: store.selectedCategory == nil,
                    action: { store.selectedCategory = nil }
                )
                ForEach(TermCategory.allCases) { category in
                    FilterChip(
                        title: category.title,
                        isSelected: store.selectedCategory == category,
                        action: { store.selectedCategory = category }
                    )
                }
            }
        }
    }

    private var statsHeader: some View {
        HStack(spacing: HLSpacing.md) {
            HLPanel {
                VStack(alignment: .leading, spacing: 4) {
                    Text("已读")
                        .font(.system(size: 12))
                        .foregroundStyle(HLColor.textTertiary)
                    Text("\(store.readCount) / \(store.allTerms.count)")
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .foregroundStyle(HLColor.mint)
                }
                .padding(HLSpacing.sm)
            }
            HLPanel {
                VStack(alignment: .leading, spacing: 4) {
                    Text("收藏")
                        .font(.system(size: 12))
                        .foregroundStyle(HLColor.textTertiary)
                    Text("\(store.favoriteCount)")
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .foregroundStyle(HLColor.mint)
                }
                .padding(HLSpacing.sm)
            }
        }
    }

    private var termList: some View {
        VStack(spacing: HLSpacing.sm) {
            ForEach(store.filteredTerms) { term in
                NavigationLink {
                    TermDetailView(term: term, store: store)
                } label: {
                    TermRow(term: term, store: store)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Term Row

struct TermRow: View {
    let term: DictionaryTerm
    @ObservedObject var store: DictionaryStore

    var body: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack {
                    HStack(spacing: 4) {
                        Image(systemName: store.isRead(term.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(store.isRead(term.id) ? HLColor.mint : HLColor.textTertiary)
                            .font(.system(size: 14))
                        Text(term.term)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(HLColor.textPrimary)
                    }
                    Spacer()
                    Text(term.category.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(HLColor.textTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(HLColor.surfaceElevated, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                }
                Text(term.definition)
                    .font(.system(size: 14))
                    .foregroundStyle(HLColor.textSecondary)
                    .lineLimit(2)
            }
            .padding(HLSpacing.md)
        }
    }
}

// MARK: - Term Detail

struct TermDetailView: View {
    let term: DictionaryTerm
    @ObservedObject var store: DictionaryStore
    @EnvironmentObject private var progressStore: LearnProgressStore
    @EnvironmentObject private var taskStore: GuidedTaskStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HLSpacing.md) {
                header
                definitionCard
                if let example = term.example { exampleCard(example) }
                relatedLessons
                relatedTerms
            }
            .padding(HLSpacing.md)
        }
        .scrollIndicators(.hidden)
        .background(HLColor.background)
        .navigationTitle("术语详情")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.markRead(term.id)
            // Feed dictionary task metric (count of unique terms read)
            taskStore.recordProgress(metric: "readTermIDs", value: Double(store.readCount))
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            HStack {
                Text(term.term)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(HLColor.textPrimary)
                Spacer()
                Button {
                    store.toggleFavorite(term.id)
                } label: {
                    Image(systemName: store.isFavorite(term.id) ? "heart.fill" : "heart")
                        .foregroundStyle(store.isFavorite(term.id) ? HLColor.mint : HLColor.textTertiary)
                        .font(.system(size: 22))
                }
            }
            HStack(spacing: HLSpacing.sm) {
                Text(term.category.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(HLColor.mint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(HLColor.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: HLRadius.sm))
                Text(term.difficulty.rawValue.capitalized)
                    .font(.system(size: 12))
                    .foregroundStyle(HLColor.textTertiary)
            }
        }
    }

    private var definitionCard: some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                Text("定义")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HLColor.mint)
                Text(term.definition)
                    .font(.system(size: 15))
                    .foregroundStyle(HLColor.textPrimary)
                Divider()
                    .background(HLColor.separator)
                Text("通俗解释")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HLColor.mint)
                Text(term.explanation)
                    .font(.system(size: 15))
                    .foregroundStyle(HLColor.textSecondary)
            }
            .padding(HLSpacing.md)
        }
    }

    private func exampleCard(_ example: String) -> some View {
        HLPanel {
            VStack(alignment: .leading, spacing: HLSpacing.sm) {
                HStack(spacing: 4) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(HLColor.mint)
                    Text("示例")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(HLColor.mint)
                }
                Text(example)
                    .font(.system(size: 14))
                    .foregroundStyle(HLColor.textPrimary)
            }
            .padding(HLSpacing.md)
        }
    }

    private var relatedLessons: some View {
        let lessons = term.relatedLessonIDs.compactMap { LearnCurriculum.lesson(id: $0) }
        guard !lessons.isEmpty else { return AnyView(EmptyView()) }
        return AnyView(
            HLPanel {
                VStack(alignment: .leading, spacing: HLSpacing.sm) {
                    Text("关联课程")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(HLColor.mint)
                    ForEach(lessons) { lesson in
                        HStack {
                            Text(lesson.title)
                                .font(.system(size: 14))
                                .foregroundStyle(HLColor.textPrimary)
                            Spacer()
                            Image(systemName: progressStore.isCompleted(lesson.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(progressStore.isCompleted(lesson.id) ? HLColor.mint : HLColor.textTertiary)
                        }
                    }
                }
                .padding(HLSpacing.md)
            }
        )
    }

    private var relatedTerms: some View {
        let related = DictionaryContent.terms.filter {
            $0.id != term.id && $0.category == term.category
        }.prefix(3)
        guard !related.isEmpty else { return AnyView(EmptyView()) }
        return AnyView(
            HLPanel {
                VStack(alignment: .leading, spacing: HLSpacing.sm) {
                    Text("同类术语")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(HLColor.mint)
                    ForEach(Array(related)) { relatedTerm in
                        HStack {
                            Text(relatedTerm.term)
                                .font(.system(size: 14))
                                .foregroundStyle(HLColor.textPrimary)
                            Spacer()
                            Image(systemName: store.isRead(relatedTerm.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(store.isRead(relatedTerm.id) ? HLColor.mint : HLColor.textTertiary)
                        }
                    }
                }
                .padding(HLSpacing.md)
            }
        )
    }
}

// MARK: - Filter Chip

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isSelected ? HLColor.background : HLColor.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? HLColor.mint : HLColor.surfaceElevated,
                    in: RoundedRectangle(cornerRadius: HLRadius.md)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: HLRadius.md)
                        .stroke(HLColor.separator, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
