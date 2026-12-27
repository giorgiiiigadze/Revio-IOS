import Foundation

@MainActor
struct KnowledgeService {
    let auth: AuthService
    func get<T: Decodable>(_ path: String) async throws -> T {
        try JSONDecoder().decode(T.self, from: await auth.authenticatedData(path))
    }
    // Follow only same-origin API links: never forward a JWT to an arbitrary pagination host.
    func nextPath(_ link: String) throws -> String {
        guard let url = URL(string: link, relativeTo: auth.baseURL)?.absoluteURL,
              url.scheme == auth.baseURL.scheme,
              // iOS sends the host in lowercase, so the server's links come back that way.
              url.host?.lowercased() == auth.baseURL.host?.lowercased(),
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
