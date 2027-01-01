import Foundation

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
    func xpTotal() async throws -> Int {
        try await progress().xp_total
    }
    func progress() async throws -> LearnerProgress { try await read("progress/") }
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
        if abandon { return try await post("practice/sessions/\(session)/abandon/") }
        // The streak counts local days, so the backend needs to know where the person is.
        return try await post("practice/sessions/\(session)/complete/", ["timezone": TimeZone.current.identifier])
    }
}
extension Notification.Name { static let revioLearningChanged = Notification.Name("Revio.LearningChanged") }
