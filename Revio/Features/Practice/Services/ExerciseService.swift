import Foundation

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
