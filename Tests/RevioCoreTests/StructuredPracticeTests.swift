import Foundation
import XCTest
@testable import RevioCore

final class StructuredPracticeTests: XCTestCase {
    private let pairs = [
        ["id": "a", "text": "Alpha"],
        ["id": "b", "text": "Beta"],
        ["id": "c", "text": "Gamma"]
    ]

    func testStructuredPayloads() throws {
        let matching = ExerciseContent.matching(
            left: pairs.map { ExerciseOption(id: $0["id"]!, text: $0["text"]!) },
            right: pairs.map { ExerciseOption(id: $0["id"]!, text: $0["text"]!) }
        )
        XCTAssertEqual(matching.initialList, ["", "", ""])
        XCTAssertEqual(matching.listPayload(["b", "c", "a"]), ["right_ids": .list(["b", "c", "a"])])
        XCTAssertNil(matching.listPayload(["b", "", "a"]))
        XCTAssertNil(matching.listPayload(["a", "a", "b"]))
        XCTAssertNil(matching.listPayload(["", "", ""]))

        let blanks = ExerciseContent.multiBlank(["A ", " and ", "."])
        XCTAssertEqual(blanks.initialList, ["", ""])
        XCTAssertNil(blanks.listPayload(["", " \n"]))
        XCTAssertEqual(blanks.listPayload(["", "answer"]), ["texts": .list(["", "answer"])])
    }

    #if DEBUG
    @MainActor
    func testOrderingRecoversPersistedAnswerAfterLostResponse() async throws {
        let sessionID = UUID(), conceptID = UUID(), exerciseID = UUID(), nextID = UUID()
        var attempt: [String: Any]?
        var submittedCount = 0
        let auth = AuthService(previewResponse: { path, method, payload in
            if method == "POST", path.hasSuffix("/answer/") {
                submittedCount += 1
                XCTAssertEqual(payload?["answer"] as? [String: [String]], ["item_ids": ["b", "a", "c"]])
                attempt = [
                    "attempt_id": UUID().uuidString, "submission_id": try XCTUnwrap(payload?["submission_id"]),
                    "exercise_id": exerciseID.uuidString, "submitted_answer": try XCTUnwrap(payload?["answer"]),
                    "evaluation_status": "completed", "evaluation_method": "deterministic", "is_correct": false,
                    "score": 0, "assessment": "incorrect", "feedback": "Review the sequence.",
                    "correct_answer": ["item_ids": ["c", "a", "b"], "reference_answer": "Gamma\nAlpha\nBeta"] as [String: Any]
                ]
                throw URLError(.networkConnectionLost)
            }
            XCTAssertEqual(path.lowercased(), "practice/sessions/\(sessionID.uuidString.lowercased())/")
            var ordering: [String: Any] = [
                "id": exerciseID.uuidString, "concept_id": conceptID.uuidString,
                "exercise_type": "ordering", "question": "Order the steps.", "difficulty": "easy",
                "position": 0, "content": ["items": self.pairs]
            ]
            if let attempt { ordering["attempt"] = attempt }
            let blanks: [String: Any] = [
                "id": nextID.uuidString, "concept_id": conceptID.uuidString,
                "exercise_type": "multi_blank", "question": "Complete the sentence.", "difficulty": "easy",
                "position": 1, "content": ["segments": ["A ", " and ", "."]]
            ]
            return try JSONSerialization.data(withJSONObject: [
                "id": sessionID.uuidString, "scope_type": "concept", "scope_id": conceptID.uuidString,
                "session_type": "practice", "status": "in_progress", "total_exercises": 2,
                "answered_exercises": attempt == nil ? 0 : 1, "skipped_exercises": 0,
                "exercises": [ordering, blanks], "results": [:]
            ])
        })
        let model = PracticeSessionModel(auth: auth, launch: .resume(sessionID))
        await model.load()
        XCTAssertEqual(model.listAnswer, ["a", "b", "c"])
        model.listAnswer.swapAt(0, 1)
        await model.submit()
        XCTAssertEqual(submittedCount, 1)
        XCTAssertEqual(model.feedback?.correct_answer?.displayText, "Gamma\nAlpha\nBeta")
        XCTAssertEqual(model.listAnswer, ["b", "a", "c"])
        XCTAssertFalse(model.needsRecovery)
        model.continueAfterFeedback()
        XCTAssertEqual(model.current?.id, nextID)
        XCTAssertEqual(model.listAnswer, ["", ""])
    }
    #endif
}
