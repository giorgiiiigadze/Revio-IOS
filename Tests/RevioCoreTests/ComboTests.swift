import XCTest
@testable import RevioCore

final class ComboTests: XCTestCase {
    private enum Answer { case right, wrong, partial, flashcard, skipped, pending, failed, open }

    private func rows(_ answers: [Answer]) throws -> [PracticeSessionExercise] {
        let payload: [[String: Any]] = answers.enumerated().map { position, answer in
            let id = UUID().uuidString
            var row: [String: Any] = ["id": id, "concept_id": UUID().uuidString, "position": position,
                                      "exercise_type": "active_recall", "question": "Q", "difficulty": "easy", "content": [:]]
            if answer == .skipped { row["skipped_at"] = position }
            guard answer != .skipped, answer != .open else { return row }
            let status: String
            switch answer {
            case .pending: status = "pending"
            case .failed: status = "failed"
            default: status = "completed"
            }
            var attempt: [String: Any] = [
                "attempt_id": UUID().uuidString, "submission_id": UUID().uuidString, "exercise_id": id,
                "submitted_answer": ["text": "A"], "feedback": "", "created_at": position,
                "evaluation_status": status,
                "evaluation_method": answer == .flashcard ? "self_assessment" : "ai"
            ]
            if answer == .right || answer == .wrong { attempt["is_correct"] = answer == .right }
            if answer == .partial { attempt["is_correct"] = false; attempt["assessment"] = "partially_correct" }
            row["attempt"] = attempt
            return row
        }
        return try JSONDecoder().decode([PracticeSessionExercise].self, from: JSONSerialization.data(withJSONObject: payload))
    }

    private func combo(_ answers: Answer...) throws -> Int { Combo.count(in: try rows(answers)) }

    func testCountsCorrectAnswersInARow() throws {
        XCTAssertEqual(try combo(), 0)
        XCTAssertEqual(try combo(.right, .right, .right, .open, .open), 3)
    }

    func testWrongAnswersAndSkipsEndTheCombo() throws {
        XCTAssertEqual(try combo(.right, .right, .wrong), 0)
        XCTAssertEqual(try combo(.right, .wrong, .right, .right), 2)
        XCTAssertEqual(try combo(.right, .skipped, .right), 1)
    }

    func testSkippingAfterAnEvaluationFailsEndsTheCombo() throws {
        var exercises = try rows([.right, .right, .failed])
        XCTAssertEqual(Combo.count(in: exercises), 2)

        exercises[2].skipped_at = Date(timeIntervalSinceReferenceDate: 3)
        XCTAssertEqual(Combo.count(in: exercises), 0)
    }

    func testFlashcardsPartialAndPendingAnswersKeepTheCombo() throws {
        XCTAssertEqual(try combo(.right, .flashcard, .partial, .right, .pending), 2)
    }

    func testCountsInTheOrderOfAnswering() throws {
        // The last one was answered first, then the wrong one.
        let answered = try rows([.wrong, .right])
        XCTAssertEqual(Combo.count(in: answered), 1)
        XCTAssertEqual(Combo.count(in: answered.reversed()), 1)
    }

    func testEveryFifthAnswerIsAStrike() {
        XCTAssertEqual((0...11).filter(Combo.isStrike), [5, 10])
    }
}
