import XCTest
@testable import RevioCore

@MainActor
final class AdditionalExercisesTests: XCTestCase {
    private func source(_ id: UUID, pending: Bool, canGenerateMore: Bool = false) -> String {
        """
        {"id":"\(id)","title":"","source_type":"text","status":"completed","knowledge_generated":true,
         "exercise_status":"completed","additional_exercises_pending":\(pending),"can_generate_more_exercises":\(canGenerateMore)}
        """
    }
    private func decoded(_ id: UUID, pending: Bool) throws -> SourceMaterial {
        try JSONDecoder().decode(SourceMaterial.self, from: Data(source(id, pending: pending).utf8))
    }

    func testPollsUntilFinishedThenRefreshesOnce() async throws {
        let (auth, model) = try await WorkflowTests().make()
        let id = UUID()
        model.source = try decoded(id, pending: true)
        var reads = 0, refreshes = 0
        Stub.handler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Revio-Exercise-Formats"), "2")
            reads += 1
            if reads == 1 { throw URLError(.networkConnectionLost) }
            return (200, self.source(id, pending: reads < 3, canGenerateMore: reads >= 3))
        }
        let observer = NotificationCenter.default.addObserver(forName: .revioLearningChanged, object: auth, queue: nil) { _ in refreshes += 1 }
        defer { NotificationCenter.default.removeObserver(observer) }
        await model.waitForAdditionalExercises(checkingEvery: .milliseconds(5))
        XCTAssertEqual(reads, 3)
        XCTAssertEqual(refreshes, 1)
        XCTAssertNil(model.additionalExercisesSourceID)
        XCTAssertEqual(model.source?.can_generate_more_exercises, true)
        XCTAssertNil(model.error)
    }

    func testDoesNotPollWhenNothingIsPending() async throws {
        let (_, model) = try await WorkflowTests().make()
        Stub.handler = { _ in XCTFail("Unexpected request"); return (500, "{}") }
        model.source = try decoded(UUID(), pending: false)
        await model.waitForAdditionalExercises(checkingEvery: .milliseconds(1))
        // Older servers omit the field.
        model.source = try JSONDecoder().decode(SourceMaterial.self, from: Data(WorkflowTests().source("completed").utf8))
        await model.waitForAdditionalExercises(checkingEvery: .milliseconds(1))
    }

    func testStopsForDeletedSourceCancellationAndSignOut() async throws {
        let (auth, model) = try await WorkflowTests().make()
        let id = UUID()
        model.source = try decoded(id, pending: true)
        Stub.handler = { _ in (404, "{}") }
        await model.waitForAdditionalExercises(checkingEvery: .milliseconds(1))
        XCTAssertEqual(model.source?.id, id)

        let cancelled = Task { await model.waitForAdditionalExercises(checkingEvery: .seconds(60)) }
        await Task.yield()
        cancelled.cancel()
        await cancelled.value

        Stub.handler = { _ in (200, self.source(id, pending: true)) }
        let signedOut = Task { await model.waitForAdditionalExercises(checkingEvery: .milliseconds(5)) }
        try await Task.sleep(for: .milliseconds(30))
        auth.clear()
        await signedOut.value
        XCTAssertNil(model.source)
    }

    func testLateCheckCannotReplaceNewlySelectedSource() async throws {
        DelayedStub.pending = [:]
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [DelayedStub.self]
        let auth = AuthService(baseURL: URL(string: "https://\(UUID()).invalid")!, session: URLSession(configuration: config))
        try await auth.login(email: "a", password: "b")
        defer { auth.clear(); DelayedStub.pending = [:] }
        let model = LearnModel(service: KnowledgeService(auth: auth))
        let first = UUID(), second = UUID()
        model.source = try decoded(first, pending: true)
        let polling = Task { await model.waitForAdditionalExercises(checkingEvery: .milliseconds(1)) }
        let path = "/api/sources/\(first)"
        var request: DelayedStub?
        for _ in 0..<200 {
            request = DelayedStub.pending.first { $0.key.hasPrefix(path) }?.value
            if request != nil { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertNotNil(request)
        model.reset()
        model.source = try decoded(second, pending: false)
        request?.finish(source(first, pending: false))
        await polling.value
        XCTAssertEqual(model.source?.id, second)
    }
}
