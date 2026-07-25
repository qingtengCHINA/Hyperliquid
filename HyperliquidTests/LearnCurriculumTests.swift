import XCTest
@testable import HyperExchange

final class LearnCurriculumTests: XCTestCase {
    func testCurriculumContainsCoreLessons() {
        XCTAssertEqual(LearnCurriculum.lessons.count, 28)

        // Core concepts the curriculum must cover (合约 / 做多做空 / 保证金 / 杠杆 / 强平)
        XCTAssertNotNil(LearnCurriculum.lesson(id: "perps-long-short"))
        XCTAssertNotNil(LearnCurriculum.lesson(id: "risk-margin"))
        XCTAssertNotNil(LearnCurriculum.lesson(id: "risk-leverage"))
        XCTAssertNotNil(LearnCurriculum.lesson(id: "risk-liquidation"))

        // Advanced topics (资金费率 / 仓位管理 / 风险收益比 / 止损止盈 / 交易心理)
        XCTAssertNotNil(LearnCurriculum.lesson(id: "perps-funding"))
        XCTAssertNotNil(LearnCurriculum.lesson(id: "risk-position"))
        XCTAssertNotNil(LearnCurriculum.lesson(id: "risk-riskreward"))
        XCTAssertNotNil(LearnCurriculum.lesson(id: "strategy-stoploss"))
        XCTAssertNotNil(LearnCurriculum.lesson(id: "psychology-fomo"))
    }

    func testLessonSectionCountMatchesSections() {
        let lesson = try! XCTUnwrap(LearnCurriculum.lesson(id: "strategy-pnl"))
        XCTAssertEqual(lesson.sectionCount, lesson.sections.count)
    }

    func testEveryLessonHasUniqueID() {
        let ids = LearnCurriculum.lessons.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "Lesson IDs must be unique")
    }

    func testEveryLessonHasAtLeastOneSection() {
        for lesson in LearnCurriculum.lessons {
            XCTAssertFalse(lesson.sections.isEmpty, "Lesson \(lesson.id) has no sections")
        }
    }

    func testEveryQuizHasValidCorrectIndex() {
        for lesson in LearnCurriculum.lessons {
            for item in lesson.quiz {
                XCTAssertGreaterThan(item.options.count, item.correctIndex,
                                     "Quiz \(item.id) in \(lesson.id) has invalid correctIndex")
            }
        }
    }
}
