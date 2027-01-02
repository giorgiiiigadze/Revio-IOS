import Foundation

#if DEBUG
@MainActor
final class PracticeSessionPreview {
    let conceptID = UUID()

    /// Every way an exercise can look. One blank and several blanks each have two.
    enum Kind: CaseIterable {
        case multipleChoice, selectAll, typedBlank, wordPieces, wordTiles, multiBlank, matching, ordering, flashcard, activeRecall
    }

    private struct Sample {
        let kind: Kind
        let type: String
        let question: String
        var content: [String: Any] = [:]
        /// Also holds the answer that list exercises are graded against.
        let reference: [String: Any]
        let explanation: String
    }

    private var samples: [Sample]
    private static let allSamples = [
        Sample(
            kind: .multipleChoice,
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
            kind: .wordPieces,
            type: "fill_in_blank",
            question: "What is the green pigment that captures light?",
            content: ["sentence": "The green pigment that captures light is {{blank}}.",
                      "pieces": ["phyll", "gen", "chlo", "plast", "ro"], "piece_separator": ""],
            reference: ["text": "chlorophyll"],
            explanation: "Chlorophyll absorbs light energy, which the plant uses for photosynthesis."
        ),
        Sample(
            kind: .activeRecall,
            type: "active_recall",
            question: "What are the two main products of photosynthesis?",
            reference: ["text": "Glucose and oxygen"],
            explanation: "Photosynthesis produces glucose and releases oxygen."
        ),
        Sample(
            kind: .flashcard,
            type: "flashcard",
            question: "What are stomata?",
            reference: ["text": "Tiny pores on leaves that regulate gas exchange."],
            explanation: "Stomata let carbon dioxide enter while oxygen and water vapor can leave."
        ),
        Sample(
            kind: .selectAll,
            type: "select_all",
            question: "Which of these does a plant need for photosynthesis?",
            content: ["options": [
                ["id": "a", "text": "Sunlight"],
                ["id": "b", "text": "Glucose"],
                ["id": "c", "text": "Water"],
                ["id": "d", "text": "Carbon dioxide"]
            ]],
            reference: ["text": "Sunlight, Water, Carbon dioxide", "option_ids": ["a", "c", "d"]],
            explanation: "Plants turn light, water and carbon dioxide into glucose, so glucose is a product."
        ),
        Sample(
            kind: .typedBlank,
            type: "fill_in_blank",
            question: "Complete the sentence.",
            content: ["sentence": "Photosynthesis takes place inside the {{blank}}."],
            reference: ["text": "chloroplast"],
            explanation: "Chloroplasts hold the chlorophyll that captures light."
        ),
        Sample(
            kind: .wordTiles,
            type: "multi_blank",
            question: "Fill in every blank.",
            content: ["segments": ["Plants take in ", " through their leaves and ", " through their roots. In the light they make ",
                                   ", and the plant uses it as food."],
                      "words": ["glucose", "water", "nitrogen", "carbon dioxide", "oxygen"]],
            reference: ["text": "1. carbon dioxide\n2. water\n3. glucose", "texts": ["carbon dioxide", "water", "glucose"],
                        "blanks": [["accepted_answers": ["carbon dioxide", "CO2"]], ["accepted_answers": ["water"]],
                                   ["accepted_answers": ["glucose"]]]],
            explanation: "Carbon dioxide and water are turned into glucose, and oxygen is released."
        ),
        Sample(
            kind: .multiBlank,
            type: "multi_blank",
            question: "Fill in every blank.",
            content: ["segments": ["Plants take in ", " through their leaves and ", " through their roots."]],
            reference: ["text": "carbon dioxide, water", "texts": ["carbon dioxide", "water"],
                        "blanks": [["accepted_answers": ["carbon dioxide"]], ["accepted_answers": ["water"]]]],
            explanation: "Carbon dioxide enters through the stomata, and roots absorb water from the soil."
        ),
        Sample(
            kind: .matching,
            type: "matching",
            question: "Match each part of the plant with its job.",
            content: ["left": [
                ["id": "l1", "text": "Roots"],
                ["id": "l2", "text": "Stem"],
                ["id": "l3", "text": "Leaves"]
            ], "right": [
                ["id": "r1", "text": "Capture light"],
                ["id": "r2", "text": "Absorb water"],
                ["id": "r3", "text": "Carry water upward"]
            ]],
            reference: ["text": "Roots → Absorb water\nStem → Carry water upward\nLeaves → Capture light",
                        "right_ids": ["r2", "r3", "r1"]],
            explanation: "Water goes in at the roots, up the stem, and is used in the leaves."
        ),
        Sample(
            kind: .ordering,
            type: "ordering",
            question: "Put the steps of photosynthesis in order.",
            content: ["items": [
                ["id": "a", "text": "Glucose is made"],
                ["id": "b", "text": "Chlorophyll absorbs light"],
                ["id": "c", "text": "Water is split and oxygen is released"]
            ]],
            reference: ["text": "Chlorophyll absorbs light\nWater is split and oxygen is released\nGlucose is made",
                        "item_ids": ["b", "c", "a"]],
            explanation: "Light energy splits water first, and that energy is then used to make glucose."
        )
    ]
    /// The word pieces question, wherever it ends up. A single exercise has no bonus.
    private var bonusPosition: Int? { samples.count > 1 ? samples.firstIndex { $0.kind == .wordPieces } : nil }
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
    /// Pass a kind for a session with only that exercise.
    init(isShuffled: Bool = true, only kind: Kind? = nil) {
        self.isShuffled = isShuffled
        let kinds: [Kind] = kind.map { [$0] } ?? [.multipleChoice, .wordPieces, .activeRecall, .flashcard]
        samples = Self.allSamples.filter { kinds.contains($0.kind) }
    }

    /// A round of questions to answer again, always in the same order.
    init(mistakes: [Kind]) {
        isShuffled = false
        samples = mistakes.compactMap { kind in Self.allSamples.first { $0.kind == kind } }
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
            guard let answer = body?["answer"] as? [String: Any],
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

    private func evaluate(_ answer: [String: Any], submissionID: String, position: Int) -> [String: Any] {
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
            let text = (answer["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let correct: Bool
            switch sample.type {
            case "multiple_choice": correct = answer["option_id"] as? String == sample.reference["option_id"] as? String
            case "select_all": correct = Set(list("option_ids", in: answer)) == Set(list("option_ids", in: sample.reference))
            case "matching": correct = list("right_ids", in: answer) == list("right_ids", in: sample.reference)
            case "ordering": correct = list("item_ids", in: answer) == list("item_ids", in: sample.reference)
            case "multi_blank": correct = list("texts", in: answer) == list("texts", in: sample.reference)
            case "active_recall": correct = text.contains("glucose") && text.contains("oxygen")
            default: correct = text == sample.reference["text"] as? String
            }
            attempt["evaluation_method"] = sample.type == "active_recall" ? "ai" : "exact_match"
            attempt["is_correct"] = correct
            attempt["score"] = correct ? 1 : 0
            attempt["assessment"] = correct ? "correct" : "incorrect"
            attempt["feedback"] = sample.explanation
        }
        return attempt
    }

    private func list(_ key: String, in answer: [String: Any]) -> [String] {
        (answer[key] as? [String] ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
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
        payload["bonus_exercise_id"] = bonusPosition.flatMap { rows[$0]["id"] }
        if completed != nil { payload["results"] = result }
        return payload
    }

    private var earnedXP: Int {
        let isCorrect = rows.map { ($0["attempt"] as? [String: Any])?["is_correct"] as? Bool == true }
        return isCorrect.count { $0 } + (bonusPosition.map { isCorrect[$0] } == true ? BonusXP.amount : 0)
    }

    private var result: [String: Any] {
        let attempts = self.attempts
        let correct = attempts.count { $0["is_correct"] as? Bool == true }
        let incorrect = attempts.count { $0["is_correct"] as? Bool == false }
        let objectiveCount = correct + incorrect
        var ratings: [String: Int] = [:]
        for attempt in attempts {
            if let rating = (attempt["submitted_answer"] as? [String: Any])?["rating"] as? String {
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
