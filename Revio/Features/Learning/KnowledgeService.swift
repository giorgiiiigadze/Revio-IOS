import Foundation

enum SourceType: String, CaseIterable, Codable { case text, prompt }
enum SourceStatus: String, Codable { case pending, processing, completed, failed }
struct SourceMaterial: Decodable, Identifiable {
    let id: UUID
    let title: String
    let source_type: String
    let knowledge_generated: Bool?
    let exercise_status: String?
    let can_generate_more_exercises: Bool?
    let additional_exercises_pending: Bool?
    let error_message: String?
    let status: SourceStatus
}
struct Subject: Decodable, Identifiable {
    let id: UUID
    let title: String
    let description: String
    let illustration_key: String?
}
struct Topic: Decodable, Identifiable {
    let id: UUID
    let subject: UUID
    let title: String
    let description: String
}
struct Concept: Decodable, Identifiable {
    let id: UUID
    let topic: UUID
    let title: String
    let explanation: String
}
struct Page<T: Decodable>: Decodable {
    let count: Int
    let next: String?
    let results: T
}
struct SourceKnowledge: Decodable {
    var subjects: [Subject]
    var topics: [Topic]
    var concepts: [Concept]
}

@MainActor
struct KnowledgeService {
    let auth: AuthService
    func get<T: Decodable>(_ path: String) async throws -> T {
        try JSONDecoder().decode(T.self, from: await auth.authenticatedData(path))
    }
    // Follow only same-origin API links: never forward a JWT to an arbitrary pagination host.
    func nextPath(_ link: String) throws -> String {
        guard let url = URL(string: link, relativeTo: auth.baseURL)?.absoluteURL,
              url.scheme == auth.baseURL.scheme, url.host == auth.baseURL.host,
              url.port == auth.baseURL.port, url.path.hasPrefix("/api/"),
              url.user == nil, url.password == nil else { throw URLError(.badServerResponse) }
        return String((URLComponents(url: url, resolvingAgainstBaseURL: true)?.percentEncodedPath ?? url.path).dropFirst(5)) + (url.query.map { "?" + $0 } ?? "")
    }
    func create(type: SourceType, text: String) async throws -> SourceMaterial {
        let data = try await auth.authenticatedData("sources/", method: "POST",
            body: ["source_type": type.rawValue, "raw_text": text])
        return try JSONDecoder().decode(SourceMaterial.self, from: data)
    }
    func process(_ id: UUID) async throws {
        _ = try await auth.authenticatedData("sources/\(id)/process/", method: "POST", timeout: 180)
    }
    func deleteConcept(_ id: UUID) async throws {
        _ = try await auth.authenticatedData("concepts/\(id.uuidString.lowercased())/", method: "DELETE")
    }
    func source(_ id: UUID) async throws -> SourceMaterial { try await get("sources/\(id)/") }
    func knowledge(_ id: UUID) async throws -> SourceKnowledge {
        var path: String? = "sources/\(id)/knowledge/"
        var result = SourceKnowledge(subjects: [], topics: [], concepts: [])
        var visited = Set<String>()
        while let current = path {
            guard visited.insert(current).inserted else { throw URLError(.badServerResponse) }
            let page: Page<SourceKnowledge> = try await get(current)
            result.subjects += page.results.subjects.filter { subject in !result.subjects.contains { $0.id == subject.id } }
            result.topics += page.results.topics.filter { topic in !result.topics.contains { $0.id == topic.id } }
            result.concepts += page.results.concepts
            path = try page.next.map(nextPath)
        }
        return result
    }
}

func learningError(_ error: Error) -> String {
    if let api = error as? APIError { return api.message }
    if let url = error as? URLError {
        switch url.code {
        case .timedOut: return "The request timed out. Check the current status before trying again."
        case .notConnectedToInternet, .networkConnectionLost: return "Connection interrupted. Check your internet connection."
        case .cancelled: return "The request was interrupted. Check the current status."
        default: return "Could not connect to the server. Please try again."
        }
    }
    return "The server response could not be read. Please try again."
}
