import Foundation

@MainActor
struct KnowledgeService {
    let auth: AuthService
    /// How often a source is checked while the server processes it.
    var processingCheckInterval: Duration = .seconds(5)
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
    /// Processes a source, which can take minutes. The answer is lost if the connection drops meanwhile,
    /// so this also checks the source and stops waiting once the server has finished.
    func process(_ id: UUID) async throws {
        try await withThrowingTaskGroup(of: Bool.self) { group in
            group.addTask { try await requestProcessing(id) }
            group.addTask { try await waitUntilProcessed(id); return true }
            defer { group.cancelAll() }
            while let finished = try await group.next(), !finished {}
        }
    }
    /// False when the connection dropped but the server is still working, so only the checks can tell when it is done.
    private func requestProcessing(_ id: UUID) async throws -> Bool {
        do {
            _ = try await auth.authenticatedData("sources/\(id)/process/", method: "POST", timeout: 180)
            return true
        } catch let error as URLError where error.code != .timedOut {
            // The concepts are saved before the exercises, so a source can look usable while it is still processing.
            guard try await source(id).status == .processing else { throw error }
            return false
        }
    }
    private func waitUntilProcessed(_ id: UUID) async throws {
        var wasProcessing = false
        var finishedChecks = 0
        // As long as the request itself may take. After that, the learner can check again or retry.
        let deadline = ContinuousClock.now + .seconds(180)
        while true {
            try await Task.sleep(for: processingCheckInterval)
            guard ContinuousClock.now < deadline else { throw URLError(.timedOut) }
            // A missed check is harmless; the next one catches up.
            guard let data = try? await auth.authenticatedData("sources/\(id)/", timeout: 10),
                  let source = try? JSONDecoder().decode(SourceMaterial.self, from: data) else { continue }
            switch source.status {
            case .processing:
                wasProcessing = true
                finishedChecks = 0
            case .completed:
                finishedChecks += 1
            case .failed where wasProcessing:
                // Before processing starts, a retried source still shows its previous failure.
                finishedChecks += 1
            default:
                finishedChecks = 0
            }
            // The real answer says more, so give it one more interval to arrive.
            guard finishedChecks >= 2 else { continue }
            if source.status == .failed { throw URLError(.networkConnectionLost) }
            return
        }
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
