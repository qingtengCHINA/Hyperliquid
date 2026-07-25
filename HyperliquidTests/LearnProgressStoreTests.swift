import XCTest
@testable import HyperExchange

@MainActor
final class LearnProgressStoreTests: XCTestCase {
    func testQuizPerfectScoreMarksLessonCompleted() {
        let store = LearnProgressStore()
        store.recordQuizScore(lessonID: "basics-market", correct: 1, total: 1)
        XCTAssertTrue(store.isCompleted("basics-market"))
        XCTAssertEqual(store.progress.quizScores["basics-market"], 100)
    }
}
