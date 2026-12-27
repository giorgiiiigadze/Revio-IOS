import XCTest
@testable import RevioCore

@MainActor
final class XPTests: XCTestCase {
    private let fixture = PersistentPracticeTests()
    private let recalls = RecallTests()

    private func session(_ type: String, status: String, correct: Int) -> [String: Any] {
        ["id": UUID().uuidString, "session_type": type, "status": status, "results": [
            "session_id": UUID().uuidString, "status": status, "total_exercises": 10, "answered_exercises": 10,
            "skipped_exercises": 0, "objective_answer_count": 10, "correct_answers": correct,
            "partially_correct_answers": 0, "incorrect_answers": 10 - correct, "flashcard_ratings": [String: Int](),
            "completed_at": "2026-12-27T10:00:00Z", "duration_seconds": 60
        ] as [String: Any]]
    }

    func testReviewsEarnDouble() {
        XCTAssertEqual(XP.earned(correctAnswers: 3, sessionType: "practice"), 3)
        XCTAssertEqual(XP.earned(correctAnswers: 3, sessionType: "recall"), 6)
    }

    func testABrainStaysFullUntilTheNextPoint() {
        XCTAssertEqual([0, 1, 9, 10, 11, 20, 21].map(XP.inCurrentBrain(total:)), [0, 1, 9, 10, 1, 10, 1])
    }

    func testTotalAddsFinishedAndEndedSessionsAndSurvivesAFailedUpdate() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        var failing = false
        Stub.handler = { request in
            let url = request.url!.absoluteString
            if url.contains("home/progress") {
                return (200, self.fixture.json(["completed_exercise_ids": [], "sessions": []]))
            }
            if url.contains("practice/sessions"), failing { return (500, "{}") }
            if url.contains("status=completed") {
                return (200, self.recalls.page([self.session("practice", status: "completed", correct: 4),
                                                self.session("recall", status: "completed", correct: 3)]))
            }
            if url.contains("status=abandoned") {
                return (200, self.recalls.page([self.session("practice", status: "abandoned", correct: 2)]))
            }
            return (200, self.recalls.page([]))
        }
        await model.refreshAll()
        XCTAssertEqual(model.xpTotal, 12)
        failing = true
        await model.refreshAll()
        XCTAssertEqual(model.xpTotal, 12); XCTAssertNil(model.error)
    }

    /// Answers the first two sample questions, skips the rest, and finishes.
    /// The second question is the hardest, so it is the bonus.
    private func practice(secondAnswer: String) async throws -> (model: PracticeSessionModel, total: Int) {
        let sample = PracticeSessionPreview()
        let auth = sample.makeAuth()
        let model = PracticeSessionModel(auth: auth, launch: .practice(.concept(sample.conceptID)))
        await model.load()
        // Three graded questions, a flashcard that earns nothing, and the bonus.
        XCTAssertEqual(model.xpEarned, 0); XCTAssertEqual(model.xpAvailable, 3 + BonusXP.amount)
        XCTAssertFalse(model.isBonus)
        model.answer = "b"
        await model.submit()
        XCTAssertEqual(model.xpEarned, 1)
        model.continueAfterFeedback()
        XCTAssertTrue(model.isBonus)
        model.answer = secondAnswer
        await model.submit()
        model.continueAfterFeedback()
        XCTAssertFalse(model.isBonus)
        await model.skip()
        await model.skip()
        await model.finish()
        XCTAssertTrue(model.isCompleted)
        return (model, try await RecallService(auth: auth).xpTotal())
    }

    func testCorrectBonusAnswerAddsExtraXPToTheSavedTotal() async throws {
        let (model, total) = try await practice(secondAnswer: "chlorophyll")
        XCTAssertEqual(model.xpEarned, 2 + BonusXP.amount); XCTAssertEqual(total, 2 + BonusXP.amount)
        // Opening the session again must not add the bonus twice.
        await model.recover()
        XCTAssertEqual(BonusXP.saved(for: try XCTUnwrap(model.session?.id)), BonusXP.amount)
    }

    func testWrongBonusAnswerAddsNothing() async throws {
        let (model, total) = try await practice(secondAnswer: "wrong")
        XCTAssertEqual(model.xpEarned, 1); XCTAssertEqual(total, 1)
    }
}
