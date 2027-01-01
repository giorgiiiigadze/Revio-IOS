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

    /// The same table the backend follows.
    func testLevelsMatchTheBackend() {
        let rows = [(0, 1, 0, 10), (9, 1, 9, 10), (10, 2, 0, 15), (24, 2, 14, 15), (25, 3, 0, 20), (45, 4, 0, 25),
                    (70, 5, 0, 30), (944, 18, 94, 95), (945, 19, 0, 100), (1045, 20, 0, 100), (1150, 21, 5, 100)]
        for (total, number, into, cost) in rows {
            XCTAssertEqual(XPLevel(total: total), XPLevel(number: number, xp_into_level: into, level_cost: cost), "\(total)")
        }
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
        XCTAssertEqual(model.level, XPLevel(number: 2, xp_into_level: 2, level_cost: 15))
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
        XCTAssertNil(model.bonusAnswerXP)
        model.listAnswer = secondAnswer
        let before = model.xpEarned
        await model.submit()
        // The coin shows exactly what the count gained.
        let gained = model.xpEarned - before
        XCTAssertEqual(model.bonusAnswerXP, gained == 0 ? nil : gained)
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

    func testReadsTheLevelAndWorksWithoutOne() async throws {
        func progress(_ json: String) async throws -> LearnerProgress {
            try await PracticeService(auth: AuthService { _, _, _ in Data(json.utf8) }).progress()
        }
        let level = try await progress(#"{"xp_total":27,"level":{"number":3,"xp_into_level":2,"level_cost":20}}"#).level
        XCTAssertEqual(level, XPLevel(number: 3, xp_into_level: 2, level_cost: 20))
        XCTAssertEqual(level.remaining, 18)
        XCTAssertEqual(level.fraction, 0.1)
        // Older servers only send the total.
        let older = try await progress(#"{"xp_total":27}"#)
        XCTAssertEqual(older.xp_total, 27)
        XCTAssertEqual(older.level, level)
    }
}
