import Foundation
import XCTest
@testable import RevioCore

final class PracticeWeekTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tbilisi")!
        calendar.firstWeekday = 2
        return calendar
    }()

    /// 7 December 2026 is a Monday.
    private func session(day: Int, hour: Int = 12, answered: Int = 3, id: UUID = UUID()) -> CompletedSession {
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
        return CompletedSession(id: id, session_type: "practice", results: SessionResult(
            session_id: id, status: "completed", total_exercises: 3, answered_exercises: answered,
            skipped_exercises: 3 - answered, objective_answer_count: answered, correct_answers: answered,
            partially_correct_answers: 0, incorrect_answers: 0, objective_accuracy_percentage: nil,
            average_objective_score: nil, flashcard_ratings: [:], completed_at: date, duration_seconds: 60,
            recall_updates: nil, recall_skips: nil))
    }

    func testFirstSessionOfTheDayMarksItsWeek() throws {
        let today = session(day: 10)
        // Sunday the 6th belongs to the week before.
        let history = [session(day: 6), session(day: 8), session(day: 9), session(day: 9, hour: 20), today]
        let week = try XCTUnwrap(PracticeWeek.relit(by: today.id, in: history, calendar: calendar))
        XCTAssertEqual(week.days.map(\.isPracticed), [false, true, true, true, false, false, false])
        XCTAssertEqual(week.days.map(\.isToday), [false, false, false, true, false, false, false])
        XCTAssertEqual(week.practicedCount, 3)
    }

    func testLaterSessionsOnTheSameDayDoNotRelight() {
        let later = session(day: 10, hour: 23)
        XCTAssertNil(PracticeWeek.relit(by: later.id, in: [session(day: 10, hour: 0), later], calendar: calendar))
    }

    func testSkippedSessionsDoNotCount() {
        let skipped = session(day: 10, hour: 9, answered: 0), real = session(day: 10, hour: 10)
        XCTAssertNil(PracticeWeek.relit(by: skipped.id, in: [skipped], calendar: calendar))
        XCTAssertNotNil(PracticeWeek.relit(by: real.id, in: [skipped, real], calendar: calendar))
    }

    func testMissingSessionDoesNotRelight() {
        XCTAssertNil(PracticeWeek.relit(by: UUID(), in: [session(day: 10)], calendar: calendar))
    }
}
