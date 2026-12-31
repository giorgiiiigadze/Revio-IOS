import Foundation

#if DEBUG
@MainActor
final class PracticeSessionPreview {
    let conceptID = UUID()

    private struct Sample {
        let type: String
        let question: String
        var content: [String: Any] = [:]
        let reference: [String: String]
        let explanation: String
    }

    private var samples = [
        Sample(
            type: "multiple_choice",
            question: "Which gas do plants take in for photosynthesis?",
            content: ["options": [
                ["id": "a", "text": "Oxygen"],
                ["id": "b", "text": "Carbon dioxide"],
                ["id": "c", "text": "Nitrogen"],
                ["id": "d", "text": "Hydrogen"]
            ]],
            reference: ["option_id": "b", "text": "Carbon dioxide"],
            explanation: "Plants use carbon dioxide to make sugars during photosynthesis."
        ),
        Sample(
            type: "fill_in_blank",
            question: "Build the missing word.",
            content: ["sentence": "The green pigment that captures light is {{blank}}.",
                      "pieces": ["phyll", "gen", "chlo", "plast", "ro"], "piece_separator": ""],
            reference: ["text": "chlorophyll"],
            explanation: "Chlorophyll absorbs light energy, which the plant uses for photosynthesis."
        ),
        Sample(
            type: "active_recall",
            question: "What are the two main products of photosynthesis?",
            reference: ["text": "Glucose and oxygen"],
            explanation: "Photosynthesis produces glucose and releases oxygen."
        ),
        Sample(
            type: "flashcard",
            question: "What are stomata?",
            reference: ["text": "Tiny pores on leaves that regulate gas exchange."],
            explanation: "Stomata let carbon dioxide enter while oxygen and water vapor can leave."
        )
    ]
    /// The word pieces question, wherever it ends up.
    private var bonusPosition: Int { samples.firstIndex { $0.type == "fill_in_blank" }! }
    private let isShuffled: Bool
    private var sessionID = UUID()
    private var status = "in_progress"
    private var rows: [[String: Any]] = []
    private var attempts: [[String: Any]] { rows.compactMap { $0["attempt"] as? [String: Any] } }
    private var skippedCount: Int { rows.count { $0["skipped_at"] != nil } }
    private var started = Date()
    private var completed: Date?
    private let dates = ISO8601DateFormatter()

    /// Every session gets a new order, like on the server. Tests need the same order each time.
    init(isShuffled: Bool = true) {
        self.isShuffled = isShuffled
    }

    func makeAuth() -> AuthService {
        AuthService(previewResponse: response)
    }

    private var sessionPath: String { "practice/sessions/\(sessionID.uuidString)/" }

    private func response(path: String, method: String, body: [String: Any]?) throws -> Data {
        let payload: [String: Any]
        switch (method, path) {
        case ("GET", "practice/sessions/?status=in_progress"):
            let history = rows.isEmpty || status != "in_progress" ? [] : [sessionHeader]
            payload = ["count": history.count, "next": NSNull(), "results": history]
        case ("GET", "progress/"):
            payload = ["xp_total": completed == nil ? 0 : earnedXP]
        case ("GET", _) where path.hasPrefix("streak/calendar/"):
            payload = ["days": [["date": RecallService.day(.now), "kind": "studied"]]]
        case ("POST", "practice/sessions/"):
            start()
            payload = session
        case ("GET", sessionPath):
            payload = session
        case ("POST", sessionPath + "answer/"):
            let position = try exercisePosition(body)
            guard let answer = body?["answer"] as? [String: String],
                  let submissionID = body?["submission_id"] as? String else { throw URLError(.badServerResponse) }
            payload = evaluate(answer, submissionID: submissionID, position: position)
            rows[position]["attempt"] = payload
        case ("POST", sessionPath + "reveal/"):
            let position = try exercisePosition(body)
            rows[position]["revealed_at"] = dates.string(from: .now)
            rows[position]["correct_answer"] = samples[position].reference
            rows[position]["explanation"] = samples[position].explanation
            payload = [:]
        case ("POST", sessionPath + "skip/"):
            rows[try exercisePosition(body)]["skipped_at"] = dates.string(from: .now)
            payload = [:]
        case ("POST", sessionPath + "complete/"), ("POST", sessionPath + "abandon/"):
            status = path.hasSuffix("abandon/") ? "abandoned" : "completed"
            completed = .now
            payload = result
        default:
            throw URLError(.unsupportedURL)
        }
        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func start() {
        sessionID = UUID()
        status = "in_progress"
        started = .now
        completed = nil
        if isShuffled { samples.shuffle() }
        rows = samples.enumerated().map { position, sample in
            ["id": UUID().uuidString, "concept_id": conceptID.uuidString, "position": position,
             "exercise_type": sample.type, "question": sample.question,
             "difficulty": position == bonusPosition ? "hard" : "easy", "content": sample.content]
        }
    }

    private func exercisePosition(_ body: [String: Any]?) throws -> Int {
        guard let id = body?["exercise_id"] as? String,
              let position = rows.firstIndex(where: { $0["id"] as? String == id }) else {
            throw URLError(.badServerResponse)
        }
        return position
    }

    private func evaluate(_ answer: [String: String], submissionID: String, position: Int) -> [String: Any] {
        let sample = samples[position]
        var attempt: [String: Any] = [
            "attempt_id": UUID().uuidString, "submission_id": submissionID, "exercise_id": rows[position]["id"]!,
            "submitted_answer": answer, "evaluation_status": "completed", "correct_answer": sample.reference,
            "explanation": sample.explanation, "created_at": dates.string(from: .now)
        ]
        if answer["rating"] != nil {
            attempt["evaluation_method"] = "self_assessment"
            attempt["feedback"] = "Self-assessment saved."
        } else {
            let text = (answer["text"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let correct: Bool
            switch sample.type {
            case "multiple_choice": correct = answer["option_id"] == sample.reference["option_id"]
            case "active_recall": correct = text.contains("glucose") && text.contains("oxygen")
            default: correct = text == sample.reference["text"]
            }
            attempt["evaluation_method"] = sample.type == "active_recall" ? "ai" : "exact_match"
            attempt["is_correct"] = correct
            attempt["score"] = correct ? 1 : 0
            attempt["assessment"] = correct ? "correct" : "incorrect"
            attempt["feedback"] = sample.explanation
        }
        return attempt
    }

    private var sessionHeader: [String: Any] {
        ["id": sessionID.uuidString, "scope_id": conceptID.uuidString, "scope_type": "concept",
         "session_type": "practice", "status": status, "started_at": dates.string(from: started)]
    }

    private var session: [String: Any] {
        var payload = sessionHeader
        payload["total_exercises"] = rows.count
        payload["answered_exercises"] = attempts.count
        payload["skipped_exercises"] = skippedCount
        payload["exercises"] = rows
        payload["bonus_exercise_id"] = rows[bonusPosition]["id"]
        if completed != nil { payload["results"] = result }
        return payload
    }

    private var earnedXP: Int {
        let isCorrect = rows.map { ($0["attempt"] as? [String: Any])?["is_correct"] as? Bool == true }
        return isCorrect.count { $0 } + (isCorrect[bonusPosition] ? BonusXP.amount : 0)
    }

    private var result: [String: Any] {
        let attempts = self.attempts
        let correct = attempts.count { $0["is_correct"] as? Bool == true }
        let incorrect = attempts.count { $0["is_correct"] as? Bool == false }
        let objectiveCount = correct + incorrect
        var ratings: [String: Int] = [:]
        for attempt in attempts {
            if let rating = (attempt["submitted_answer"] as? [String: String])?["rating"] {
                ratings[rating, default: 0] += 1
            }
        }
        let end = completed ?? .now
        var payload: [String: Any] = [
            "session_id": sessionID.uuidString, "status": status, "total_exercises": rows.count,
            "answered_exercises": attempts.count, "skipped_exercises": skippedCount,
            "objective_answer_count": objectiveCount, "correct_answers": correct, "incorrect_answers": incorrect,
            "partially_correct_answers": 0, "flashcard_ratings": ratings,
            "completed_at": dates.string(from: end), "duration_seconds": end.timeIntervalSince(started),
            "recall_updates": [], "xp": ["earned": earnedXP, "total": earnedXP]
        ]
        if status == "completed" {
            payload["streak"] = ["current_streak": 1, "extended": !attempts.isEmpty, "freezes_used": 0, "freeze_earned": false]
        }
        if objectiveCount > 0 {
            let average = Double(correct) / Double(objectiveCount)
            payload["objective_accuracy_percentage"] = average * 100
            payload["average_objective_score"] = average
        }
        return payload
    }
}
#endif
