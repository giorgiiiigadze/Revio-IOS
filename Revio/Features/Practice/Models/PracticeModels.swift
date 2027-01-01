import Foundation

struct ReferenceAnswer: Decodable {
    let option_id: String?
    /// Every correct option of a select-all exercise.
    var option_ids: [String]? = nil
    /// The right order of an ordering exercise.
    var item_ids: [String]? = nil
    /// The right description for each item of a matching exercise.
    var right_ids: [String]? = nil
    /// What fits each blank of a text with several blanks.
    var blanks: [BlankReference]? = nil
    let text: String?
    let accepted_answers: [String]?
    let reference_answer: String?
    let key_points: [String]?
    /// Whether each blank was filled in right. Nil if the server did not say what fits.
    func blankResults(for answer: [String]) -> [Bool]? {
        guard let blanks, blanks.count == answer.count else { return nil }
        return zip(blanks, answer).map { $0.accepts($1) }
    }
    var displayText: String? { text ?? reference_answer ?? accepted_answers?.joined(separator: ", ") }
}
struct BlankReference: Decodable {
    let accepted_answers: [String]
    var case_sensitive: Bool? = nil

    /// Compares like the server, which ignores extra spaces and usually upper and lower case.
    func accepts(_ text: String) -> Bool {
        func normalize(_ text: String) -> String {
            let text = text.precomposedStringWithCanonicalMapping.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return case_sensitive == true ? text : text.folding(options: .caseInsensitive, locale: nil)
        }
        return accepted_answers.contains { normalize($0) == normalize(text) }
    }
}
/// How one option of a select-all exercise is shown. Everything stays picked or unpicked until the correct options are known.
enum OptionMark: Equatable {
    case unpicked, picked, right, wrong, missed

    init(_ id: String, picked: [String], correct: [String]?) {
        switch (picked.contains(id), correct?.contains(id)) {
        case (true, nil): self = .picked
        case (true, true?): self = .right
        case (true, false?): self = .wrong
        case (false, true?): self = .missed
        case (false, _): self = .unpicked
        }
    }
}
enum FlashcardRating: String, CaseIterable { case again, hard, good, easy }
enum ExerciseAnswerValue: Decodable, Equatable, ExpressibleByStringLiteral {
    case text(String), list([String])

    init(stringLiteral value: String) { self = .text(value) }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            self = .text(text)
        } else {
            self = .list(try container.decode([String].self))
        }
    }

    var text: String? {
        if case .text(let value) = self { return value }
        return nil
    }

    var list: [String]? {
        if case .list(let value) = self { return value }
        return nil
    }

    var jsonValue: Any {
        switch self {
        case .text(let value): return value
        case .list(let value): return value
        }
    }
}

struct ExerciseAttempt: Decodable, Identifiable {
    let attempt_id: UUID
    var id: UUID { attempt_id }
    let submission_id: UUID
    let exercise_id: UUID
    let submitted_answer: [String: ExerciseAnswerValue]
    let evaluation_status: String
    let evaluation_method: String
    let is_correct: Bool?
    let score: Double?
    let feedback: String
    let assessment: String?
    let correct_answer: ReferenceAnswer?
    let explanation: String?
    let missing_key_points: [String]?
    let demonstrated_key_points: [String]?
    let misconceptions: [String]?
    let created_at: Date?
    var completed: Bool { evaluation_status == "completed" }
}
struct PracticeSessionExercise: Decodable, Identifiable {
    let exercise: Exercise
    var id: UUID { exercise.id }
    let position: Int
    var skipped_at: Date?
    let revealed_at: Date?
    var attempt: ExerciseAttempt?
    let correct_answer: ReferenceAnswer?
    let explanation: String?
    var resolved: Bool { skipped_at != nil || attempt?.completed == true }
    var hasActivity: Bool { skipped_at != nil || revealed_at != nil || attempt != nil }
    var lastActivityAt: Date? { [skipped_at, revealed_at, attempt?.created_at].compactMap { $0 }.max() }
    enum CodingKeys: String, CodingKey { case position, skipped_at, revealed_at, attempt, correct_answer, explanation }
    init(from decoder: Decoder) throws {
        exercise = try Exercise(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        position = try c.decode(Int.self, forKey: .position)
        skipped_at = try c.decodeIfPresent(Date.self, forKey: .skipped_at)
        revealed_at = try c.decodeIfPresent(Date.self, forKey: .revealed_at)
        attempt = try c.decodeIfPresent(ExerciseAttempt.self, forKey: .attempt)
        correct_answer = try c.decodeIfPresent(ReferenceAnswer.self, forKey: .correct_answer)
        explanation = try c.decodeIfPresent(String.self, forKey: .explanation)
    }
}
struct RecallUpdate: Decodable, Identifiable {
    let concept_id: UUID
    var id: UUID { concept_id }
    let concept_title: String
    let next_review_at: Date
}
struct SessionResult: Decodable {
    let session_id: UUID
    let status: String
    let total_exercises: Int
    let answered_exercises: Int
    let skipped_exercises: Int
    let objective_answer_count: Int
    let correct_answers: Int
    let partially_correct_answers: Int
    let incorrect_answers: Int
    let objective_accuracy_percentage: Double?
    let average_objective_score: Double?
    let flashcard_ratings: [String: Int]
    let completed_at: Date
    let duration_seconds: Double
    let recall_updates: [RecallUpdate]?
    let recall_skips: [RecallSkip]?
    /// Missing from sessions finished before the backend tracked XP and streaks.
    let xp: SessionXP?
    let streak: SessionStreak?
}
struct RecallSkip: Decodable { let concept_id: UUID; let reason: String }

struct PracticeSession: Decodable, Identifiable {
    let id: UUID
    let scope_type: String
    let scope_id: UUID?
    let session_type: String
    let status: String
    let total_exercises: Int
    private(set) var answered_exercises: Int
    private(set) var skipped_exercises: Int
    private(set) var hasStarted: Bool
    let lastActivityAt: Date?
    private(set) var exercises: [PracticeSessionExercise]
    /// The question worth extra XP. Short sessions have none.
    let bonusExerciseID: UUID?
    let results: SessionResult?

    var lastInteractedExerciseID: UUID? {
        exercises.filter(\.hasActivity).max { lhs, rhs in
            let lhsActivity = lhs.lastActivityAt ?? .distantPast
            let rhsActivity = rhs.lastActivityAt ?? .distantPast
            if lhsActivity == rhsActivity { return lhs.position < rhs.position }
            return lhsActivity < rhsActivity
        }?.id
    }

    /// The question that opens when the session continues, or the last one once all are resolved.
    var resumeExerciseID: UUID? { exercises.first { !$0.resolved }?.id ?? lastInteractedExerciseID }

    /// The session with a saved answer added, so it need not be downloaded again. Nil if the answer is not part of it.
    func recording(_ attempt: ExerciseAttempt) -> Self? {
        updating(attempt.exercise_id) { $0.attempt = attempt }
    }

    func skipping(_ exercise: UUID) -> Self? {
        updating(exercise) { $0.skipped_at = .now }
    }

    private func updating(_ exercise: UUID, change: (inout PracticeSessionExercise) -> Void) -> Self? {
        guard let position = exercises.firstIndex(where: { $0.id == exercise }) else { return nil }
        var copy = self
        change(&copy.exercises[position])
        copy.hasStarted = true
        copy.answered_exercises = copy.exercises.count { $0.attempt?.completed == true }
        copy.skipped_exercises = copy.exercises.count { $0.skipped_at != nil }
        return copy
    }

    var remainingExercises: Int { exercises.count(where: { !$0.resolved }) }
    var progress: Double {
        guard total_exercises > 0 else { return 0 }
        return Double(total_exercises - remainingExercises) / Double(total_exercises)
    }

    enum CodingKeys: String, CodingKey {
        case id, scope_type, scope_id, session_type, status, total_exercises, answered_exercises
        case skipped_exercises, has_started, last_activity_at, started_at, exercises, results
        case bonus_exercise_id
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        scope_type = try c.decode(String.self, forKey: .scope_type)
        scope_id = try c.decodeIfPresent(UUID.self, forKey: .scope_id)
        session_type = try c.decode(String.self, forKey: .session_type)
        status = try c.decode(String.self, forKey: .status)
        lastActivityAt = try c.decodeIfPresent(Date.self, forKey: .last_activity_at)
            ?? c.decodeIfPresent(Date.self, forKey: .started_at)
        total_exercises = try c.decode(Int.self, forKey: .total_exercises)
        answered_exercises = try c.decode(Int.self, forKey: .answered_exercises)
        skipped_exercises = try c.decode(Int.self, forKey: .skipped_exercises)
        exercises = try c.decode([PracticeSessionExercise].self, forKey: .exercises).sorted { $0.position < $1.position }
        // Older servers still expose the persisted activity on each assignment.
        hasStarted = try c.decodeIfPresent(Bool.self, forKey: .has_started)
            ?? exercises.contains(where: \.hasActivity)
        bonusExerciseID = try c.decodeIfPresent(UUID.self, forKey: .bonus_exercise_id)
        // The backend uses {} for results until finalization.
        if status == "in_progress" { results = nil } else { results = try c.decode(SessionResult.self, forKey: .results) }
        guard Set(exercises.map(\.id)).count == exercises.count,
              Set(exercises.map(\.position)).count == exercises.count,
              exercises.count == total_exercises else {
            throw DecodingError.dataCorruptedError(forKey: .exercises, in: c, debugDescription: "Invalid assignments")
        }
    }
}
struct SessionHistory: Decodable, Identifiable {
    let id: UUID
    let scope_type: String
    let scope_id: UUID?
    let session_type: String
    let status: String
    let lastActivityAt: Date?
    enum CodingKeys: String, CodingKey { case id, scope_type, scope_id, session_type, status, last_activity_at, started_at }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        scope_type = try c.decode(String.self, forKey: .scope_type)
        session_type = try c.decode(String.self, forKey: .session_type)
        status = try c.decode(String.self, forKey: .status)
        lastActivityAt = try c.decodeIfPresent(Date.self, forKey: .last_activity_at)
            ?? c.decodeIfPresent(Date.self, forKey: .started_at)
        // Django's compact history uses str(scope_id): an all-recall scope becomes
        // the literal "None". Detail/create correctly return JSON null instead.
        if scope_type == "all", try c.decodeIfPresent(String.self, forKey: .scope_id) == "None" {
            scope_id = nil
        } else {
            scope_id = try c.decodeIfPresent(UUID.self, forKey: .scope_id)
        }
    }
}
