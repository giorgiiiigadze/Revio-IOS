import Foundation

struct ExerciseOption: Codable, Identifiable, Equatable {
    let id: String
    let text: String
}
enum ExerciseContent: Equatable {
    case multipleChoice([ExerciseOption]), flashcard, fillInBlank(String), activeRecall
    case unsupported(String), invalid
}
struct Exercise: Decodable, Identifiable {
    let id: UUID
    let concept_id: UUID
    let exercise_type: String
    let question: String
    let difficulty: String
    let content: ExerciseContent
    enum CodingKeys: String, CodingKey { case id, concept_id, exercise_type, question, difficulty, content }
    private struct Choice: Decodable { let options: [ExerciseOption] }
    private struct Blank: Decodable { let sentence: String }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        concept_id = try c.decode(UUID.self, forKey: .concept_id)
        exercise_type = try c.decode(String.self, forKey: .exercise_type)
        question = try c.decode(String.self, forKey: .question)
        difficulty = try c.decode(String.self, forKey: .difficulty)
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { content = .invalid; return }
        switch exercise_type {
        case "multiple_choice":
            if let value = try? c.decode(Choice.self, forKey: .content), value.options.count == 4,
               Set(value.options.map(\.id)).count == 4,
               value.options.allSatisfy({ !$0.id.isEmpty && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                content = .multipleChoice(value.options)
            } else { content = .invalid }
        case "fill_in_blank":
            if let value = try? c.decode(Blank.self, forKey: .content), value.sentence.components(separatedBy: "{{blank}}").count == 2 {
                content = .fillInBlank(value.sentence)
            } else { content = .invalid }
        case "flashcard", "active_recall":
            if let object = try? c.decode([String: String].self, forKey: .content), object.isEmpty {
                content = exercise_type == "flashcard" ? .flashcard : .activeRecall
            } else { content = .invalid }
        default: content = .unsupported(exercise_type)
        }
    }
}

enum PracticeTarget: Equatable {
    case source(UUID), subject(UUID), topic(UUID), concept(UUID)
    var scope: String {
        switch self { case .source: return "source"; case .subject: return "subject"; case .topic: return "topic"; case .concept: return "concept" }
    }
    var id: UUID { switch self { case .source(let id), .subject(let id), .topic(let id), .concept(let id): return id } }
    var path: String? {
        switch self {
        case .source(let id): return "sources/\(id.uuidString.lowercased())/exercises/"
        case .subject, .topic: return nil
        case .concept(let id): return "concepts/\(id.uuidString.lowercased())/exercises/"
        }
    }
}
@MainActor
struct ExerciseService {
    let auth: AuthService
    func exercises(_ target: PracticeTarget, type: String? = nil, difficulty: String? = nil) async throws -> [Exercise] {
        guard let resourcePath = target.path else {
            throw APIError(status: 0, message: "Open a persistent practice session for subject or topic practice.")
        }
        var components = URLComponents()
        components.queryItems = [type.map { URLQueryItem(name: "exercise_type", value: $0) },
                                 difficulty.map { URLQueryItem(name: "difficulty", value: $0) }].compactMap { $0 }
        var path: String? = resourcePath + (components.percentEncodedQuery.map { "?" + $0 } ?? "")
        var result: [Exercise] = [], visited = Set<String>(), ids = Set<UUID>()
        let knowledge = KnowledgeService(auth: auth)
        while let current = path {
            guard visited.count < 100, visited.insert(current).inserted else { throw APIError(status: 0, message: "Exercise pagination exceeded its safe limit. No session was started.") }
            let page: Page<[Exercise]> = try await knowledge.get(current)
            for exercise in page.results {
                guard ids.insert(exercise.id).inserted else { throw URLError(.badServerResponse) }
                result.append(exercise)
            }
            guard result.count <= 5000 else { throw URLError(.dataLengthExceedsMaximum) }
            path = try page.next.map(knowledge.nextPath)
        }
        return result
    }
    func exercise(_ id: UUID) async throws -> Exercise {
        try await KnowledgeService(auth: auth).get("exercises/\(id.uuidString.lowercased())/")
    }
    func retryGeneration(_ id: UUID) async throws {
        let source = try await KnowledgeService(auth: auth).source(id)
        guard source.knowledge_generated == true,
              source.exercise_status == "failed" || source.exercise_status == "pending" || source.exercise_status == "processing" else {
            throw APIError(status: 409, message: "Check generation status before retrying. Exercises may already be ready or still processing.")
        }
        _ = try await auth.authenticatedData("sources/\(id.uuidString.lowercased())/exercises/generate/", method: "POST", timeout: 180)
    }
}
