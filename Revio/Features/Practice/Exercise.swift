import Foundation

struct ExerciseOption: Codable, Identifiable, Equatable {
    let id: String
    let text: String
}
enum ExerciseContent: Equatable {
    case multipleChoice([ExerciseOption]), flashcard, fillInBlank(String), activeRecall
    case matching(left: [ExerciseOption], right: [ExerciseOption])
    case ordering([ExerciseOption]), selectAll([ExerciseOption]), multiBlank([String])
    case unsupported(String), invalid

    var initialList: [String] {
        switch self {
        case .matching(let left, _): return Array(repeating: "", count: left.count)
        case .ordering(let items): return items.map(\.id)
        case .multiBlank(let segments): return Array(repeating: "", count: segments.count - 1)
        default: return []
        }
    }

    func listPayload(_ values: [String]) -> [String: ExerciseAnswerValue]? {
        switch self {
        case .matching(let left, let right) where values.count == left.count:
            let selected = values.filter { !$0.isEmpty }
            guard !selected.isEmpty, Set(selected).count == selected.count,
                  Set(selected).isSubset(of: Set(right.map(\.id))) else { return nil }
            return ["right_ids": .list(values)]
        case .ordering(let items) where values.count == items.count && Set(values) == Set(items.map(\.id)):
            return ["item_ids": .list(values)]
        case .selectAll(let options) where !values.isEmpty && Set(values).count == values.count
            && Set(values).isSubset(of: Set(options.map(\.id))):
            return ["option_ids": .list(values)]
        case .multiBlank(let segments) where values.count == segments.count - 1
            && values.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }):
            return ["texts": .list(values)]
        default: return nil
        }
    }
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
    private struct Pairs: Decodable { let left: [ExerciseOption]; let right: [ExerciseOption] }
    private struct Order: Decodable { let items: [ExerciseOption] }
    private struct Segments: Decodable { let segments: [String] }

    private static func valid(_ options: [ExerciseOption], count: ClosedRange<Int>) -> Bool {
        count.contains(options.count) && Set(options.map(\.id)).count == options.count
            && options.allSatisfy { !$0.id.isEmpty && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        concept_id = try c.decode(UUID.self, forKey: .concept_id)
        exercise_type = try c.decode(String.self, forKey: .exercise_type)
        question = try c.decode(String.self, forKey: .question)
        difficulty = try c.decode(String.self, forKey: .difficulty)
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { content = .invalid; return }
        switch exercise_type {
        case "multiple_choice", "select_all":
            if let value = try? c.decode(Choice.self, forKey: .content), Self.valid(value.options, count: 4...4) {
                content = exercise_type == "select_all" ? .selectAll(value.options) : .multipleChoice(value.options)
            } else { content = .invalid }
        case "matching":
            if let value = try? c.decode(Pairs.self, forKey: .content),
               Self.valid(value.left, count: 3...5), Self.valid(value.right, count: value.left.count...value.left.count) {
                content = .matching(left: value.left, right: value.right)
            } else { content = .invalid }
        case "ordering":
            if let value = try? c.decode(Order.self, forKey: .content), Self.valid(value.items, count: 3...6) {
                content = .ordering(value.items)
            } else { content = .invalid }
        case "multi_blank":
            if let value = try? c.decode(Segments.self, forKey: .content), (3...5).contains(value.segments.count) {
                content = .multiBlank(value.segments)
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
    func generateMore(_ id: UUID) async throws -> Int {
        struct Result: Decodable { let exercises_created: Int }
        let data = try await auth.authenticatedData("sources/\(id.uuidString.lowercased())/exercises/generate-more/",
                                                    method: "POST", timeout: 180)
        return try JSONDecoder().decode(Result.self, from: data).exercises_created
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
