//
//  TradeJournalStore.swift
//  HyperExchange
//
//  Local trade journal for educational review (decision, emotion, notes).
//

import Foundation
import Combine

struct TradeJournalEntry: Identifiable, Codable, Hashable {
    let id: String
    var coin: String
    var side: String          // "多" / "空" / "复盘"
    var emotion: String       // e.g. FOMO, 冷静, 焦虑
    var decision: String      // why enter / exit
    var outcome: String       // result / what happened
    var lesson: String        // what to improve next time
    var relatedTradeID: String?
    var createdAt: Date
}

@MainActor
final class TradeJournalStore: ObservableObject {
    @Published private(set) var entries: [TradeJournalEntry] = []

    private let key = "hl_trade_journal"

    init() {
        load()
    }

    var count: Int { entries.count }

    @discardableResult
    func add(
        coin: String,
        side: String,
        emotion: String,
        decision: String,
        outcome: String,
        lesson: String,
        relatedTradeID: String? = nil
    ) -> TradeJournalEntry {
        let entry = TradeJournalEntry(
            id: UUID().uuidString,
            coin: coin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : coin,
            side: side,
            emotion: emotion,
            decision: decision,
            outcome: outcome,
            lesson: lesson,
            relatedTradeID: relatedTradeID,
            createdAt: Date()
        )
        entries.insert(entry, at: 0)
        save()
        return entry
    }

    func delete(id: String) {
        entries.removeAll { $0.id == id }
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([TradeJournalEntry].self, from: data)
        else {
            entries = []
            return
        }
        entries = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
