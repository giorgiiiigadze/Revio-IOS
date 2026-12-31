import XCTest
@testable import RevioCore

@MainActor
final class XPTests: XCTestCase {
    private let fixture = PersistentPracticeTests()
    private let recalls = RecallTests()

    func testReviewsEarnDouble() {
        XCTAssertEqual(XP.earned(correctAnswers: 3, sessionType: "practice"), 3)
        XCTAssertEqual(XP.earned(correctAnswers: 3, sessionType: "recall"), 6)
    }

    func testABrainStaysFullUntilTheNextPoint() {
        XCTAssertEqual([0, 1, 9, 10, 11, 20, 21].map(XP.inCurrentBrain(total:)), [0, 1, 9, 10, 1, 10, 1])
    }

    func testTotalComesFromTheServerAndSurvivesAFailedUpdate() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        var failing = false
        Stub.handler = { request in
            let url = request.url!.absoluteString
            if url.contains("home/progress") {
                return (200, self.fixture.json(["completed_exercise_ids": [], "sessions": []]))
            }
            if url.hasSuffix("/api/progress/") {
                return failing ? (500, "{}")
                    : (200, self.fixture.json(["xp_total": 12, "xp_per_brain": 10, "filled_brains": 1, "xp_in_current_brain": 2]))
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
    /// The sample server makes the second question the bonus.
    private func practice(secondAnswer: [String]) async throws -> (model: PracticeSessionModel, total: Int) {
        let sample = PracticeSessionPreview(isShuffled: false)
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
        model.listAnswer = secondAnswer
        await model.submit()
        model.continueAfterFeedback()
        XCTAssertFalse(model.isBonus)
        await model.skip()
        await model.skip()
        await model.finish()
        XCTAssertTrue(model.isCompleted)
        return (model, try await PracticeService(auth: auth).xpTotal())
    }

    func testCorrectBonusAnswerAddsExtraXPToTheSavedTotal() async throws {
        let (model, total) = try await practice(secondAnswer: ["chlo", "ro", "phyll"])
        XCTAssertEqual(model.xpEarned, 2 + BonusXP.amount); XCTAssertEqual(total, 2 + BonusXP.amount)
        // Opening the session again shows the same amount.
        await model.recover()
        XCTAssertEqual(model.xpEarned, 2 + BonusXP.amount)
    }

    func testWrongBonusAnswerAddsNothing() async throws {
        let (model, total) = try await practice(secondAnswer: ["chlo", "ro", "plast"])
        XCTAssertEqual(model.xpEarned, 1); XCTAssertEqual(total, 1)
    }
}
