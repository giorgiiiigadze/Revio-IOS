import Foundation

/// Dates stay as instants; calendar queries use local day strings separately.
enum LearningJSON {
    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: text) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: text) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid timestamp"))
            }
            return date
        }
        return decoder
    }
}
struct ReferenceAnswer: Decodable {
    let option_id: String?
    let text: String?
    let accepted_answers: [String]?
    let reference_answer: String?
    let key_points: [String]?
    var displayText: String? { text ?? reference_answer ?? accepted_answers?.joined(separator: ", ") }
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
    let skipped_at: Date?
    let revealed_at: Date?
    let attempt: ExerciseAttempt?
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
}
struct RecallSkip: Decodable { let concept_id: UUID; let reason: String }

struct PracticeSession: Decodable, Identifiable {
    let id: UUID
    let scope_type: String
    let scope_id: UUID?
    let session_type: String
    let status: String
    let total_exercises: Int
    let answered_exercises: Int
    let skipped_exercises: Int
    let hasStarted: Bool
    let lastActivityAt: Date?
    let exercises: [PracticeSessionExercise]
    let results: SessionResult?

    var lastInteractedExerciseID: UUID? {
        exercises.filter(\.hasActivity).max { lhs, rhs in
            let lhsActivity = lhs.lastActivityAt ?? .distantPast
            let rhsActivity = rhs.lastActivityAt ?? .distantPast
            if lhsActivity == rhsActivity { return lhs.position < rhs.position }
            return lhsActivity < rhsActivity
        }?.id
    }

    var remainingExercises: Int { exercises.count(where: { !$0.resolved }) }
    var progress: Double {
        guard total_exercises > 0 else { return 0 }
        return Double(total_exercises - remainingExercises) / Double(total_exercises)
    }

    enum CodingKeys: String, CodingKey {
        case id, scope_type, scope_id, session_type, status, total_exercises, answered_exercises
        case skipped_exercises, has_started, last_activity_at, started_at, exercises, results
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
@MainActor
struct PracticeService {
    let auth: AuthService
    func read<T: Decodable>(_ path: String) async throws -> T {
        try LearningJSON.decoder().decode(T.self, from: await auth.authenticatedData(path))
    }
    func post<T: Decodable>(_ path: String, _ body: [String: Any] = [:], timeout: TimeInterval = 30) async throws -> T {
        try LearningJSON.decoder().decode(T.self, from: await auth.authenticatedData(path, method: "POST", body: body, timeout: timeout))
    }
    func history() async throws -> [SessionHistory] {
        try await pages("practice/sessions/?status=in_progress")
    }
    func pages<T: Decodable>(_ path: String, maxPages: Int? = 100) async throws -> [T] {
        var next: String? = path, visited = Set<String>(), result: [T] = []
        while let path = next {
            guard maxPages.map({ visited.count < $0 }) != false,
                  visited.insert(path).inserted else { throw URLError(.badServerResponse) }
            let page: Page<[T]> = try await read(path)
            result += page.results
            next = try page.next.map(KnowledgeService(auth: auth).nextPath)
        }
        return result
    }
    func session(_ id: UUID) async throws -> PracticeSession { try await read("practice/sessions/\(id)/") }
    func create(_ target: PracticeTarget, size: Int? = nil) async throws -> PracticeSession {
        var body: [String: Any] = ["scope_type": target.scope, "scope_id": target.id.uuidString]
        if let size { body["size"] = size }
        return try await post("practice/sessions/", body)
    }
    func answer(_ session: UUID, exercise: UUID, submission: UUID, payload: [String: ExerciseAnswerValue], retry: Bool) async throws -> ExerciseAttempt {
        try await post("practice/sessions/\(session)/answer/", ["exercise_id": exercise.uuidString,
            "submission_id": submission.uuidString, "answer": payload.mapValues(\.jsonValue), "retry_failed": retry], timeout: 180)
    }
    func action(_ session: UUID, _ action: String, exercise: UUID) async throws {
        _ = try await auth.authenticatedData("practice/sessions/\(session)/\(action)/", method: "POST", body: ["exercise_id": exercise.uuidString])
    }
    func finalize(_ session: UUID, abandon: Bool = false) async throws -> SessionResult {
        try await post("practice/sessions/\(session)/\(abandon ? "abandon" : "complete")/")
    }
}
extension Notification.Name { static let revioLearningChanged = Notification.Name("Revio.LearningChanged") }
