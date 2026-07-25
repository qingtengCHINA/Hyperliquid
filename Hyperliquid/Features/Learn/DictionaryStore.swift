//
//  DictionaryStore.swift
//  HyperExchange
//
//  术语词典状态管理：浏览、搜索、收藏、已读记录。
//

import Foundation
import Combine

@MainActor
final class DictionaryStore: ObservableObject {
    @Published private(set) var readTermIDs: Set<String> = []
    @Published private(set) var favoriteTermIDs: Set<String> = []
    @Published var searchQuery: String = ""
    @Published var selectedCategory: TermCategory? = nil
    
    private let readKey = "hl_dict_read"
    private let favKey = "hl_dict_fav"
    
    init() {
        load()
    }
    
    var allTerms: [DictionaryTerm] { DictionaryContent.terms }
    
    var filteredTerms: [DictionaryTerm] {
        var result = allTerms
        if let cat = selectedCategory {
            result = result.filter { $0.category == cat }
        }
        if !searchQuery.isEmpty {
            let lower = searchQuery.lowercased()
            result = result.filter {
                $0.term.lowercased().contains(lower) ||
                $0.definition.lowercased().contains(lower) ||
                $0.explanation.lowercased().contains(lower)
            }
        }
        return result
    }
    
    var readCount: Int { readTermIDs.count }
    var favoriteCount: Int { favoriteTermIDs.count }
    
    func markRead(_ id: String) {
        readTermIDs.insert(id)
        save()
    }
    
    func isRead(_ id: String) -> Bool { readTermIDs.contains(id) }
    
    func toggleFavorite(_ id: String) {
        if favoriteTermIDs.contains(id) {
            favoriteTermIDs.remove(id)
        } else {
            favoriteTermIDs.insert(id)
        }
        save()
    }
    
    func isFavorite(_ id: String) -> Bool { favoriteTermIDs.contains(id) }
    
    func termsForLesson(_ lessonID: String) -> [DictionaryTerm] {
        DictionaryContent.related(to: lessonID)
    }
    
    private func load() {
        if let data = UserDefaults.standard.data(forKey: readKey),
           let decoded = try? JSONDecoder().decode(Set<String>.self, from: data) {
            readTermIDs = decoded
        }
        if let data = UserDefaults.standard.data(forKey: favKey),
           let decoded = try? JSONDecoder().decode(Set<String>.self, from: data) {
            favoriteTermIDs = decoded
        }
    }
    
    private func save() {
        if let data = try? JSONEncoder().encode(readTermIDs) {
            UserDefaults.standard.set(data, forKey: readKey)
        }
        if let data = try? JSONEncoder().encode(favoriteTermIDs) {
            UserDefaults.standard.set(data, forKey: favKey)
        }
    }
}
