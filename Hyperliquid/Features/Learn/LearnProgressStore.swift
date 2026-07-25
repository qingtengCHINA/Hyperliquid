//
//  LearnProgressStore.swift
//  HyperExchange
//

import Foundation
import Combine

@MainActor
final class LearnProgressStore: ObservableObject {
    @Published private(set) var progress: LearnProgress
    private let key = "hl_learn_progress"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(LearnProgress.self, from: data) {
            progress = decoded
        } else {
            progress = LearnProgress()
        }
    }

    func markOpened(_ lessonID: String) {
        progress.lastOpenedLessonID = lessonID
        save()
    }

    func markCompleted(_ lessonID: String) {
        progress.completedLessonIDs.insert(lessonID)
        save()
    }

    func recordQuizScore(lessonID: String, correct: Int, total: Int) {
        guard total > 0 else { return }
        progress.quizScores[lessonID] = Int((Double(correct) / Double(total)) * 100)
        if correct == total {
            progress.completedLessonIDs.insert(lessonID)
        }
        save()
    }

    func isCompleted(_ lessonID: String) -> Bool {
        progress.completedLessonIDs.contains(lessonID)
    }

    var completionFraction: Double {
        let total = LearnCurriculum.lessons.count
        guard total > 0 else { return 0 }
        return Double(progress.completedCount) / Double(total)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(progress) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
