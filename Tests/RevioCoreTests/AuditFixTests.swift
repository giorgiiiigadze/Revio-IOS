import XCTest
@testable import RevioCore

final class DelayedStub: URLProtocol {
    static var pending: [String: DelayedStub] = [:]
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let path = request.url!.path
        if path.contains("login") { finish(#"{"access":"a","refresh":"r"}"#) }
        else { Self.pending[path] = self }
    }
    func finish(_ json: String, status: Int = 200) {
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
@MainActor final class AuditFixTests: XCTestCase {
    func testOfflineSignoutClearsMemoryAndKeychain() async throws {
        let (auth, _) = try await WorkflowTests().make()
        Stub.handler = { _ in throw URLError(.notConnectedToInternet) }
        do { try await auth.logout() } catch {}
        XCTAssertFalse(auth.hasSession)
        XCTAssertFalse(AuthService(baseURL: auth.baseURL).hasSession)
    }
    func testLateRefreshCannotRestoreClearedSession() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [DelayedStub.self]
        let auth = AuthService(baseURL: URL(string: "https://\(UUID()).invalid")!, session: URLSession(configuration: config))
        try await auth.login(email: "a", password: "b")
        let task = Task { try await auth.refresh() }
        var pending: DelayedStub?
        for _ in 0..<200 {
            pending = DelayedStub.pending.values.first
            if pending != nil { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertNotNil(pending)
        auth.clear()
        pending?.finish(#"{"access":"late","refresh":"late"}"#)
        _ = await task.result
        XCTAssertFalse(auth.hasSession)
        XCTAssertFalse(AuthService(baseURL: auth.baseURL).hasSession)
        DelayedStub.pending = [:]
    }
    func testSwitchingToPendingSourceClearsOldKnowledgeEvenOnFailure() async throws {
        let (_, model) = try await WorkflowTests().make()
        let a = UUID(), b = UUID()
        func source(_ id: UUID) throws -> SourceMaterial {
            try JSONDecoder().decode(SourceMaterial.self, from: Data("{\"id\":\"\(id)\",\"title\":\"\",\"source_type\":\"text\",\"status\":\"pending\"}".utf8))
        }
        model.source = try source(a)
        model.knowledge = SourceKnowledge(subjects: [], topics: [], concepts: [])
        Stub.handler = { _ in throw URLError(.networkConnectionLost) }
        await model.recover(try source(b))
        XCTAssertEqual(model.source?.id, b)
        XCTAssertNil(model.knowledge)
    }
    func testProcessingExerciseRetryReachesBackendConflict() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let id = UUID()
        var posts = 0
        Stub.handler = { request in
            if request.httpMethod == "POST" { posts += 1; return (409, #"{"detail":"Exercise generation is already processing."}"#) }
            return (200, "{\"id\":\"\(id)\",\"title\":\"\",\"source_type\":\"text\",\"status\":\"processing\",\"knowledge_generated\":true,\"exercise_status\":\"processing\"}")
        }
        do { try await ExerciseService(auth: auth).retryGeneration(id); XCTFail() }
        catch let error as APIError { XCTAssertEqual(error.status, 409) }
        XCTAssertEqual(posts, 1)
    }
    func testOutOfOrderSourceRequestsCannotRestorePreviousSelection() async throws {
        DelayedStub.pending = [:]
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [DelayedStub.self]
        let auth = AuthService(baseURL: URL(string: "https://\(UUID()).invalid")!, session: URLSession(configuration: config))
        try await auth.login(email: "a", password: "b")
        defer { auth.clear(); DelayedStub.pending = [:] }
        let model = LearnModel(service: KnowledgeService(auth: auth))
        func source(_ id: UUID) throws -> SourceMaterial {
            try JSONDecoder().decode(SourceMaterial.self, from: Data("{\"id\":\"\(id)\",\"title\":\"\",\"source_type\":\"text\",\"status\":\"pending\"}".utf8))
        }
        let a = try source(UUID()), b = try source(UUID())
        let first = Task { await model.recover(a) }
        for _ in 0..<200 {
            if DelayedStub.pending.count == 1 { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        let second = Task { await model.recover(b) }
        for _ in 0..<200 {
            if DelayedStub.pending.count == 2 { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(DelayedStub.pending.count, 2)
        let response = { (id: UUID) in "{\"id\":\"\(id)\",\"title\":\"\",\"source_type\":\"text\",\"status\":\"pending\"}" }
        DelayedStub.pending.values.first { $0.request.url!.path.contains(b.id.uuidString) }?.finish(response(b.id))
        await second.value
        DelayedStub.pending.values.first { $0.request.url!.path.contains(a.id.uuidString) }?.finish(response(a.id))
        await first.value
        XCTAssertEqual(model.source?.id, b.id)
        XCTAssertNil(model.knowledge)
        XCTAssertFalse(model.busy)
    }

    func testRefreshOnALockedDeviceKeepsTheSessionAndSavesItLater() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let write = auth.writeItem
        var refreshes = 0
        Stub.handler = { request in
            if request.url!.path.contains("token/refresh") {
                refreshes += 1
                return (200, #"{"access":"new-access","refresh":"new-refresh"}"#)
            }
            return request.value(forHTTPHeaderField: "Authorization") == "Bearer new-access" ? (200, "{}") : (401, "{}")
        }
        auth.writeItem = { _, _ in errSecInteractionNotAllowed }
        _ = try await auth.authenticatedData("progress/")
        XCTAssertTrue(auth.hasSession)

        auth.writeItem = write
        _ = try await auth.authenticatedData("progress/")
        // A relaunch reads the new tokens, so it does not present the used one.
        _ = try await AuthService(baseURL: auth.baseURL, session: auth.session).authenticatedData("progress/")
        XCTAssertEqual(refreshes, 1)
    }

    func testFailedRefreshThenSignoutLeavesNoSession() async throws {
        let (auth, _) = try await WorkflowTests().make()
        Stub.handler = { _ in (401, #"{"detail":"Invalid refresh token."}"#) }
        do { try await auth.refresh(); XCTFail() } catch {}
        try await auth.logout()
        XCTAssertFalse(auth.hasSession)
        XCTAssertFalse(AuthService(baseURL: auth.baseURL).hasSession)
    }

    func testLogoutClearsLearningStateImmediately() async throws {
        let (auth, model) = try await WorkflowTests().make()
        model.text = "Private notes"
        model.knowledge = SourceKnowledge(subjects: [], topics: [], concepts: [])
        model.busy = true
        auth.clear()
        XCTAssertNil(model.knowledge)
        XCTAssertNil(model.source)
        XCTAssertEqual(model.text, "")
        XCTAssertFalse(model.busy)
    }

}
