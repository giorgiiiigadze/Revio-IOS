import XCTest
@testable import RevioCore
import Foundation

final class Stub: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, String))!
    /// Holds back single responses without blocking the thread that all requests share.
    static var delay: ((URLRequest) -> TimeInterval)?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let delay = Self.delay?(request), delay > 0 else { return respond() }
        Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { _ in self.respond() }
    }
    private func respond() {
        do {
            let (status, json) = try Self.handler(request)
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(json.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}

@MainActor
final class WorkflowTests: XCTestCase {
    let id = UUID()
    func make() async throws -> (AuthService, LearnModel) {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Stub.self]
        let auth = AuthService(baseURL: URL(string: "https://\(UUID()).invalid")!, session: URLSession(configuration: config))
        Stub.handler = { _ in (200, #"{"access":"test-access","refresh":"test-refresh"}"#) }
        try await auth.login(email: "test@example.invalid", password: "test")
        addTeardownBlock { await auth.clear() }
        return (auth, LearnModel(service: KnowledgeService(auth: auth)))
    }
    func source(_ status: String) -> String {
        #"{"id":"\#(id)","title":"","source_type":"text","status":"\#(status)"}"#
    }
    func testValidationAndSourceTypes() async throws {
        let (_, model) = try await make()
        var calls = 0
        Stub.handler = { _ in calls += 1; return (500, "{}") }
        model.text = "  \n"
        await model.submit()
        XCTAssertEqual(calls, 0)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(SourceType.allCases.map(\.rawValue), ["text", "prompt"])
    }
    func testCopiedNotesJoinTheDraftUnlessTooLong() async throws {
        let (_, model) = try await make()
        model.type = .prompt
        model.addCopiedNote("First"); model.addCopiedNote("Second")
        XCTAssertEqual(model.text, "First\n\nSecond"); XCTAssertEqual(model.type, .text)
        model.addCopiedNote(String(repeating: "a", count: LearnModel.maximumTextLength))
        XCTAssertEqual(model.text, "First\n\nSecond"); XCTAssertNotNil(model.error)
        model.addCopiedNote("Third")
        XCTAssertNil(model.error)
    }
    func testTimestampsWithAndWithoutFractions() throws {
        let dates = try LearningJSON.decoder().decode([Date].self, from: Data(#"["2026-03-07T10:00:00Z","2026-03-07T10:00:00.500000Z","2026-03-07T14:00:00+04:00"]"#.utf8))
        XCTAssertEqual(dates[1].timeIntervalSince(dates[0]), 0.5, accuracy: 0.001)
        XCTAssertEqual(dates[2], dates[0])
        XCTAssertThrowsError(try LearningJSON.decoder().decode([Date].self, from: Data(#"["nope"]"#.utf8)))
    }
    func testSubmissionProcessingAndDuplicateGuard() async throws {
        for type in SourceType.allCases {
            let (_, model) = try await make()
            model.type = type; model.text = " Study notes "
            var paths: [String] = []
            Stub.handler = { request in
                paths.append(URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path)
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-access")
                if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path == "/api/sources/" {
                    XCTAssertEqual(request.httpMethod, "POST")
                    // URLProtocol receives upload bodies as streams on some Foundation versions.
                    return (201, self.source("pending"))
                }
                if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/process/") {
                    XCTAssertEqual(request.httpMethod, "POST")
                    XCTAssertEqual(request.timeoutInterval, 180)
                    return (200, "{}")
                }
                if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/knowledge/") {
                    return (200, #"{"count":0,"next":null,"results":{"subjects":[],"topics":[],"concepts":[]}}"#)
                }
                return (200, self.source("completed"))
            }
            await model.submit()
            XCTAssertEqual(model.phase, .completed)
            XCTAssertEqual(paths.count, 4)
            await model.submit()
            XCTAssertEqual(paths.count, 4)
        }
    }
    func testTimeoutRecoveryChecksThenAllowsExplicitBackendGuardedRetry() async throws {
        let (_, model) = try await make()
        model.text = "Notes"
        var posts = 0
        Stub.handler = { request in
            if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path == "/api/sources/" { return (201, self.source("pending")) }
            if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/process/") { posts += 1; throw URLError(.timedOut) }
            return (200, self.source("processing"))
        }
        await model.submit()
        XCTAssertEqual(model.phase, .failed)
        XCTAssertEqual(model.source?.status, .processing)
        await model.recover()
        XCTAssertEqual(posts, 1)
        await model.recover(retry: true)
        XCTAssertEqual(posts, 2)
    }
    /// Runs a submission whose processing answer never arrives, while the source reports these statuses in turn.
    private func submitLosingTheAnswer(statuses: [String]) async throws -> (model: LearnModel, seconds: TimeInterval) {
        let (auth, _) = try await make()
        let model = LearnModel(service: KnowledgeService(auth: auth, processingCheckInterval: .milliseconds(20)))
        model.text = "Notes"
        var remaining = statuses
        Stub.delay = { $0.url!.path.contains("/process") ? 5 : 0 }
        addTeardownBlock { Stub.delay = nil }
        Stub.handler = { request in
            let path = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path
            if path == "/api/sources/" { return (201, self.source("pending")) }
            if path.hasSuffix("/knowledge/") {
                return (200, #"{"count":0,"next":null,"results":{"subjects":[],"topics":[],"concepts":[]}}"#)
            }
            return (200, self.source(remaining.count > 1 ? remaining.removeFirst() : remaining[0]))
        }
        let start = Date()
        await model.submit()
        return (model, Date().timeIntervalSince(start))
    }
    func testLostProcessingAnswerStillOpensTheFinishedLesson() async throws {
        let (model, seconds) = try await submitLosingTheAnswer(statuses: ["pending", "processing", "completed"])
        XCTAssertEqual(model.phase, .completed)
        XCTAssertFalse(model.busy)
        XCTAssertLessThan(seconds, 4)
    }
    func testLostProcessingAnswerStillReportsAFailure() async throws {
        let (model, seconds) = try await submitLosingTheAnswer(statuses: ["processing", "failed"])
        XCTAssertEqual(model.phase, .failed)
        XCTAssertEqual(model.source?.status, .failed)
        XCTAssertFalse(model.busy)
        XCTAssertLessThan(seconds, 4)
    }
    func testDroppedConnectionKeepsWaitingForTheExercises() async throws {
        let (auth, _) = try await make()
        let model = LearnModel(service: KnowledgeService(auth: auth, processingCheckInterval: .milliseconds(20)))
        model.text = "Notes"
        // The concepts are saved, but the exercises are still being made when the connection drops.
        var remaining = ["processing", "processing", "processing", "completed"]
        var openedAfter: String?
        Stub.handler = { request in
            let path = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path
            if path == "/api/sources/" { return (201, self.source("pending")) }
            if path.hasSuffix("/process/") { throw URLError(.networkConnectionLost) }
            if path.hasSuffix("/knowledge/") {
                openedAfter = remaining[0]
                return (200, #"{"count":0,"next":null,"results":{"subjects":[],"topics":[],"concepts":[]}}"#)
            }
            let status = remaining.count > 1 ? remaining.removeFirst() : remaining[0]
            return (200, #"{"id":"\#(self.id)","title":"","source_type":"text","status":"\#(status)","knowledge_generated":true}"#)
        }
        await model.submit()
        XCTAssertEqual(openedAfter, "completed")
        XCTAssertEqual(model.source?.status, .completed)
        XCTAssertEqual(model.phase, .completed)
        XCTAssertEqual(model.revision, 1)
    }
    func testUnsentProcessingRequestFailsAtOnce() async throws {
        let (_, model) = try await make()
        model.text = "Notes"
        Stub.handler = { request in
            let path = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path
            if path == "/api/sources/" { return (201, self.source("pending")) }
            if path.hasSuffix("/process/") { throw URLError(.cannotConnectToHost) }
            return (200, self.source("pending"))
        }
        await model.submit()
        XCTAssertEqual(model.phase, .failed)
        XCTAssertFalse(model.busy)
    }
    func testFailedProcessingRetriesExistingSource() async throws {
        let (_, model) = try await make()
        model.text = "Notes"
        var creates = 0
        Stub.handler = { request in
            if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path == "/api/sources/" { creates += 1; return (201, self.source("pending")) }
            if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/process/") { return (503, "{}") }
            return (200, self.source("failed"))
        }
        await model.submit()
        await model.recover(retry: true)
        XCTAssertEqual(creates, 1)
        XCTAssertEqual(model.phase, .failed)
    }
    func testUnusableTextReturnsToDraftAndCanBeSentAgain() async throws {
        let (_, model) = try await make()
        model.type = .prompt; model.text = "Hello"
        var creates = 0
        Stub.handler = { request in
            let path = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path
            if path == "/api/sources/" { creates += 1; return (201, self.source("pending")) }
            if path.hasSuffix("/process/") { return (422, #"{"detail":"Nothing to learn"}"#) }
            return (200, self.source("failed"))
        }
        await model.submit()
        XCTAssertNil(model.source)
        XCTAssertFalse(model.busy)
        XCTAssertEqual(model.text, "Hello")
        XCTAssertEqual(model.type, .prompt)
        XCTAssertTrue(try XCTUnwrap(model.error).contains("Try a topic"))
        await model.submit()
        XCTAssertEqual(creates, 2)
    }
    func testNoteWithoutEnoughFactsReturnsToDraftAsANote() async throws {
        let (_, model) = try await make()
        model.type = .text; model.text = "Short note"
        Stub.handler = { request in
            let path = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path
            if path == "/api/sources/" { return (201, self.source("pending")) }
            if path.hasSuffix("/process/") { return (422, #"{"detail":"No evidence"}"#) }
            return (200, self.source("failed"))
        }
        await model.submit()
        XCTAssertNil(model.source)
        XCTAssertEqual(model.text, "Short note")
        XCTAssertEqual(model.type, .text)
        XCTAssertTrue(try XCTUnwrap(model.error).contains("Add more detail"))
    }
    func testRetryUsesSavedSourceAndDisplaysItsResolvedType() async throws {
        let (_, model) = try await make()
        model.text = "Teach me how a model learns"
        var created = 0
        var processed = 0
        Stub.handler = { request in
            let path = request.url!.path
            if path.hasSuffix("/process") || path.hasSuffix("/process/") {
                processed += 1
                return processed == 1 ? (502, "{}") : (200, "{}")
            }
            if path.hasSuffix("/knowledge") || path.hasSuffix("/knowledge/") {
                return (200, #"{"count":0,"next":null,"results":{"subjects":[],"topics":[],"concepts":[]}}"#)
            }
            if request.httpMethod == "POST" {
                created += 1
                return (201, self.source("pending"))
            }
            if processed < 2 {
                return (200, #"{"id":"\#(self.id)","title":"","source_type":"text","status":"failed","error_message":"Revio couldn’t find enough supporting facts."}"#)
            }
            return (200, #"{"id":"\#(self.id)","title":"","source_type":"prompt","status":"completed","knowledge_generated":true,"exercise_status":"completed"}"#)
        }
        await model.submit()
        XCTAssertEqual(model.error, "Revio couldn’t find enough supporting facts.")
        await model.recover(retry: true)
        XCTAssertEqual(model.phase, .completed)
        XCTAssertEqual(model.source?.source_type, "prompt")
        XCTAssertEqual(model.source?.id, id)
        XCTAssertEqual(created, 1)
        XCTAssertEqual(processed, 2)
    }

    func testAuthenticationFailureClearsSession() async throws {
        let (auth, _) = try await make()
        Stub.handler = { _ in (401, #"{"detail":"Please sign in."}"#) }
        do { _ = try await auth.authenticatedData("subjects/"); XCTFail() } catch {}
        XCTAssertFalse(auth.hasSession)
    }
    func testPaginationAndOriginValidation() async throws {
        let (auth, _) = try await make()
        let service = KnowledgeService(auth: auth)
        XCTAssertEqual(try service.nextPath(auth.baseURL.absoluteString + "/api/subjects/?page=2"), "subjects/?page=2")
        XCTAssertThrowsError(try service.nextPath("https://untrusted.invalid/api/subjects/"))
        let mixedCase = KnowledgeService(auth: AuthService(baseURL: URL(string: "http://My-Mac.local:8001")!))
        XCTAssertEqual(try mixedCase.nextPath("http://my-mac.local:8001/api/practice/sessions/?page=2"), "practice/sessions/?page=2")
        XCTAssertThrowsError(try mixedCase.nextPath("http://my-mac.local:8002/api/subjects/"))
        Stub.handler = { _ in (200, #"{"count":0,"next":null,"results":[]}"#) }
        let page: Page<[Subject]> = try await service.get("subjects/")
        XCTAssertEqual(page.count, 0)
    }
    func testKnowledgeFollowsAllPages() async throws {
        let (auth, _) = try await make()
        let service = KnowledgeService(auth: auth)
        var calls = 0
        Stub.handler = { _ in
            calls += 1
            let next = calls == 1 ? "\"\(auth.baseURL.absoluteString)/api/sources/\(self.id)/knowledge/?page=2\"" : "null"
            return (200, "{\"count\":0,\"next\":\(next),\"results\":{\"subjects\":[],\"topics\":[],\"concepts\":[]}}")
        }
        _ = try await service.knowledge(id)
        XCTAssertEqual(calls, 2)
    }
    func testDeleteConceptUpdatesCachedKnowledgeOnlyAfterSuccess() async throws {
        let (auth, model) = try await make()
        let conceptID = UUID()
        let siblingID = UUID()
        model.knowledge = SourceKnowledge(subjects: [], topics: [], concepts: [
            Concept(id: conceptID, topic: id, title: "Eigenvalues", explanation: ""),
            Concept(id: siblingID, topic: id, title: "Eigenvectors", explanation: "")
        ])

        Stub.handler = { _ in (500, "{}") }
        do {
            try await model.deleteConcept(conceptID)
            XCTFail("Expected deletion to fail")
        } catch {
            XCTAssertEqual((error as? APIError)?.status, 500)
        }
        XCTAssertEqual(model.knowledge?.concepts.map(\.id), [conceptID, siblingID])

        let changed = expectation(forNotification: .revioLearningChanged, object: auth)
        Stub.handler = { request in
            XCTAssertEqual(request.httpMethod, "DELETE")
            XCTAssertEqual(request.url?.path(percentEncoded: false), "/api/concepts/\(conceptID.uuidString.lowercased())/")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-access")
            return (204, "")
        }
        try await model.deleteConcept(conceptID)
        XCTAssertEqual(model.knowledge?.concepts.map(\.id), [siblingID])
        await fulfillment(of: [changed], timeout: 1)
    }
    func testBusyPreventsDuplicateSubmission() async throws {
        let (_, model) = try await make()
        model.text = "Notes"; model.busy = true
        var calls = 0
        Stub.handler = { _ in calls += 1; return (500, "{}") }
        await model.submit()
        XCTAssertEqual(calls, 0)
    }
    func testMultipleSubjectsAndTopicsDecoding() throws {
        let subject = UUID(), topic = UUID()
        let json = """
        {"subjects":[{"id":"\(subject)","title":"A","description":""},{"id":"\(UUID())","title":"B","description":""}],
        "topics":[{"id":"\(topic)","subject":"\(subject)","title":"T","description":""},{"id":"\(UUID())","subject":"\(subject)","title":"U","description":""}],
        "concepts":[{"id":"\(UUID())","topic":"\(topic)","title":"C","explanation":"Explanation"}]}
        """
        let value = try JSONDecoder().decode(SourceKnowledge.self, from: Data(json.utf8))
        XCTAssertEqual(value.subjects.count, 2)
        XCTAssertEqual(value.topics.count, 2)
        XCTAssertEqual(value.concepts.first?.explanation, "Explanation")
    }
}
