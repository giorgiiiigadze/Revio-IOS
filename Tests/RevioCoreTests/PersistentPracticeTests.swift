import XCTest
@testable import RevioCore

@MainActor
final class PersistentPracticeTests: XCTestCase {
    let sessionID = UUID(), exerciseID = UUID(), conceptID = UUID(), scopeID = UUID()
    var submissionID = UUID()
    func json(_ value: Any) -> String { String(data: try! JSONSerialization.data(withJSONObject: value), encoding: .utf8)! }
    func body(_ request: URLRequest) -> [String: Any] {
        var data = request.httpBody ?? Data()
        if data.isEmpty, let stream = request.httpBodyStream {
            stream.open(); defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable { let count = stream.read(&buffer, maxLength: buffer.count); if count <= 0 { break }; data.append(buffer, count: count) }
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }
    func exercise(type: String = "active_recall", position: Int = 0, attempt: [String: Any]? = nil, revealed: Bool = false, skipped: Bool = false, id: UUID? = nil) -> [String: Any] {
        var content: [String: Any] = [:]
        if type == "multiple_choice" { content = ["options": ["a", "b", "c", "d"].map { ["id": $0, "text": $0.uppercased()] }] }
        if type == "fill_in_blank" { content = ["sentence": "A {{blank}} B"] }
        var row: [String: Any] = ["id": (id ?? exerciseID).uuidString, "concept_id": conceptID.uuidString, "exercise_type": type, "question": "Explain this concept", "difficulty": "easy", "content": content, "position": position, "skipped_at": skipped ? "2026-12-06T10:00:00Z" : NSNull(), "revealed_at": revealed ? "2026-12-06T10:00:00.123456Z" : NSNull()]
        if let attempt { row["attempt"] = attempt }
        if revealed { row["correct_answer"] = ["text": "Real backend answer"]; row["explanation"] = "Backend explanation" }
        return row
    }
    func attempt(status: String = "completed", assessment: String = "partially_correct", method: String = "ai", payload: [String: String] = ["text": "My explanation"]) -> [String: Any] {
        ["attempt_id": UUID().uuidString, "submission_id": submissionID.uuidString, "exercise_id": exerciseID.uuidString,
         "submitted_answer": payload, "evaluation_status": status, "evaluation_method": method,
         "is_correct": method == "self_assessment" ? NSNull() : assessment == "correct", "score": method == "self_assessment" ? NSNull() : assessment == "correct" ? 1.0 : 0.5,
         "feedback": "Actual educational feedback", "assessment": assessment,
         "correct_answer": ["reference_answer": "Reference", "option_id": "b", "accepted_answers": ["accepted"]]]
    }
    func session(_ rows: [[String: Any]], status: String = "in_progress") -> String {
        json(["id": sessionID.uuidString, "scope_type": "concept", "scope_id": scopeID.uuidString, "session_type": "practice", "status": status,
              "total_exercises": rows.count, "answered_exercises": rows.filter { ($0["attempt"] as? [String: Any])?["evaluation_status"] as? String == "completed" }.count,
              "skipped_exercises": rows.filter { $0["skipped_at"] is String }.count, "exercises": rows, "results": status == "in_progress" ? [:] : result(status: status)])
    }
    func result(status: String = "completed", objective: Bool = true) -> [String: Any] {
        ["session_id": sessionID.uuidString, "status": status, "total_exercises": 1, "answered_exercises": 1, "skipped_exercises": 0,
         "objective_answer_count": objective ? 1 : 0, "correct_answers": 0, "partially_correct_answers": objective ? 1 : 0, "incorrect_answers": 0,
         "objective_accuracy_percentage": objective ? 0 : NSNull(), "average_objective_score": objective ? 0.5 : NSNull(),
         "flashcard_ratings": ["again": 0, "hard": 0, "good": objective ? 0 : 1, "easy": 0], "duration_seconds": 30.2,
         "completed_at": "2026-12-06T12:00:00Z", "recall_updates": [["concept_id": conceptID.uuidString, "concept_title": "Concept", "next_review_at": "2026-12-06T12:01:00.123Z"]]]
    }
    func model(_ auth: AuthService) -> PracticeSessionModel { PracticeSessionModel(auth: auth, launch: .resume(sessionID)) }
    #if DEBUG
    func testPracticePreviewRunsThroughFeedbackResumeAndCompletion() async {
        let preview = PracticeSessionPreview(isShuffled: false)
        let target = SessionLaunch.practice(.concept(preview.conceptID))
        let model = PracticeSessionModel(auth: preview.makeAuth(), launch: target)
        await model.load()
        XCTAssertEqual(model.current?.exercise_type, "multiple_choice")
        model.answer = "a"
        await model.submit()
        XCTAssertEqual(model.feedback?.is_correct, false)
        XCTAssertEqual(model.feedback?.correct_answer?.option_id, "b")
        model.continueAfterFeedback()
        XCTAssertEqual(model.progress, 0.25)

        let resumed = PracticeSessionModel(auth: preview.makeAuth(), launch: target)
        await resumed.load()
        XCTAssertEqual(resumed.session?.id, model.session?.id)
        XCTAssertEqual(resumed.current?.exercise_type, "fill_in_blank")
        resumed.listAnswer = ["chlo", "ro", "phyll"]
        await resumed.submit()
        XCTAssertEqual(resumed.feedback?.is_correct, true)
        resumed.continueAfterFeedback()

        XCTAssertEqual(resumed.current?.exercise_type, "active_recall")
        await resumed.skip()
        XCTAssertEqual(resumed.current?.exercise_type, "flashcard")
        await resumed.reveal()
        XCTAssertNotNil(resumed.row?.revealed_at)
        await resumed.submit(rating: .good)
        XCTAssertEqual(resumed.feedback?.evaluation_method, "self_assessment")
        resumed.continueAfterFeedback()
        XCTAssertTrue(resumed.readyToComplete)

        await resumed.finish()
        XCTAssertTrue(resumed.isCompleted)
        XCTAssertNil(resumed.error)
        XCTAssertEqual(resumed.result?.correct_answers, 1)
        XCTAssertEqual(resumed.result?.incorrect_answers, 1)
        XCTAssertEqual(resumed.result?.skipped_exercises, 1)
        XCTAssertEqual(resumed.result?.flashcard_ratings, ["good": 1])
    }
    #endif

    func testHomeResumeCoverShowsTheNextQuestion() async throws {
        let skipped = exercise(position: 2, skipped: true)
        let untouched = exercise(position: 0, id: UUID())
        let answeredID = UUID()
        var answer = attempt()
        answer["exercise_id"] = answeredID.uuidString
        answer["created_at"] = "2026-12-06T10:01:00Z"
        let answered = exercise(position: 1, attempt: answer, id: answeredID)

        let afterSkip = try LearningJSON.decoder().decode(
            PracticeSession.self, from: Data(session([untouched, skipped]).utf8)
        )
        let afterAnswer = try LearningJSON.decoder().decode(
            PracticeSession.self, from: Data(session([untouched, answered, skipped]).utf8)
        )

        let allResolved = try LearningJSON.decoder().decode(
            PracticeSession.self, from: Data(session([answered, skipped]).utf8)
        )

        XCTAssertEqual(afterSkip.resumeExerciseID, afterSkip.exercises.first?.id)
        XCTAssertEqual(afterAnswer.resumeExerciseID, afterAnswer.exercises.first?.id)
        XCTAssertNotEqual(afterSkip.resumeExerciseID, exerciseID)
        XCTAssertEqual(allResolved.resumeExerciseID, answeredID)
    }

    func testSessionCreationAllScopesAndOrdering() async throws {
        let (auth, _) = try await WorkflowTests().make()
        for target in [PracticeTarget.source(scopeID), .subject(scopeID), .topic(scopeID), .concept(scopeID)] {
            var posts = 0
            Stub.handler = { request in
                if request.httpMethod == "GET" { return (200, self.json(["count": 0, "next": NSNull(), "results": []])) }
                posts += 1
                XCTAssertEqual(URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path, "/api/practice/sessions/")
                XCTAssertEqual(self.body(request)["scope_type"] as? String, target.scope)
                return (201, self.session([self.exercise(position: 1, id: UUID()), self.exercise(position: 0)]))
            }
            let model = PracticeSessionModel(auth: auth, launch: .practice(target))
            await model.load(); XCTAssertNil(model.error); XCTAssertEqual(model.current?.id, exerciseID)
            await model.load(); XCTAssertEqual(posts, 1)
        }
    }
    func testPracticeStartsAtSelectedExercise() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let selectedID = UUID()
        Stub.handler = { request in
            if request.httpMethod == "GET" {
                return (200, self.json(["count": 0, "next": NSNull(), "results": []]))
            }
            XCTAssertEqual(self.body(request)["size"] as? Int, 2)
            return (201, self.session([self.exercise(), self.exercise(position: 1, id: selectedID)]))
        }

        let model = PracticeSessionModel(
            auth: auth,
            launch: .practice(.concept(conceptID)),
            preferredExercise: (selectedID, 2)
        )
        await model.load()

        XCTAssertNil(model.error)
        XCTAssertEqual(model.current?.id, selectedID)
    }

    func testAnswersUseBackendFeedbackAndContinue() async throws {
        let (auth, _) = try await WorkflowTests().make()
        for type in ["multiple_choice", "fill_in_blank", "active_recall"] {
            for assessment in ["correct", "partially_correct", "incorrect"] {
                var saved: [String: Any]?
                let model = model(auth)
                Stub.handler = { request in
                    if request.httpMethod == "POST" {
                        let body = self.body(request)
                        self.submissionID = UUID(uuidString: body["submission_id"] as! String)!
                        let payload = body["answer"] as! [String: String]
                        XCTAssertEqual(payload, [type == "multiple_choice" ? "option_id" : "text": type == "multiple_choice" ? "a" : "My explanation"])
                        saved = self.attempt(assessment: assessment, payload: payload)
                        return (200, self.json(saved!))
                    }
                    return (200, self.session([self.exercise(type: type, attempt: saved)]))
                }
                await model.load(); model.answer = type == "multiple_choice" ? "a" : "My explanation"
                XCTAssertTrue(model.canContinue); await model.submit()
                XCTAssertEqual(model.feedback?.assessment, assessment)
                XCTAssertEqual(model.feedback?.feedback, "Actual educational feedback")
                XCTAssertTrue(model.inputLocked); XCTAssertEqual(model.progress, 1)
                XCTAssertFalse(model.readyToComplete); model.continueAfterFeedback(); XCTAssertTrue(model.readyToComplete)
            }
        }
    }
    func testTimeoutReconciliationAndDuplicateAnswerPrevention() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = model(auth)
        var saved: [String: Any]?, posts = 0
        Stub.handler = { request in
            if request.httpMethod == "POST" {
                posts += 1; let payload = self.body(request)
                self.submissionID = UUID(uuidString: payload["submission_id"] as! String)!
                saved = self.attempt(); throw URLError(.timedOut)
            }
            return (200, self.session([self.exercise(attempt: saved)]))
        }
        await model.load(); model.answer = "My explanation"; await model.submit()
        XCTAssertNotNil(model.feedback); XCTAssertNil(model.error); XCTAssertFalse(model.needsRecovery)
        await model.submit(); XCTAssertEqual(posts, 1)
    }
    func testUnknownSubmissionMustReconcileAndReuseImmutablePayload() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = model(auth)
        var posts: [[String: Any]] = [], reads = 0
        Stub.handler = { request in
            if request.httpMethod == "POST" { posts.append(self.body(request)); throw URLError(.timedOut) }
            reads += 1
            if reads > 1 { throw URLError(.networkConnectionLost) }
            return (200, self.session([self.exercise()]))
        }
        await model.load(); model.answer = "My explanation"; await model.submit()
        XCTAssertTrue(model.needsRecovery); XCTAssertNil(model.feedback)
        await model.submit(); XCTAssertEqual(posts.count, 1)
        Stub.handler = { request in
            if request.httpMethod == "POST" {
                posts.append(self.body(request)); self.submissionID = UUID(uuidString: posts[1]["submission_id"] as! String)!
                return (200, self.json(self.attempt()))
            }
            return (200, self.session([self.exercise()]))
        }
        await model.recover(); model.answer = "Changed UI text"
        await model.submit()
        XCTAssertEqual(posts[0]["submission_id"] as? String, posts[1]["submission_id"] as? String)
        XCTAssertEqual(posts[1]["answer"] as? [String: String], ["text": "My explanation"])
    }
    func testFailedAndPendingEvaluationsAreNeverIncorrect() async throws {
        let (auth, _) = try await WorkflowTests().make()
        for state in ["failed", "processing", "pending"] {
            let model = model(auth); var retried = false
            Stub.handler = { request in
                if request.httpMethod == "POST" { retried = true; XCTAssertEqual(self.body(request)["retry_failed"] as? Bool, true) }
                return (200, request.httpMethod == "POST" ? self.json(self.attempt(status: state)) : self.session([self.exercise(attempt: self.attempt(status: state))]))
            }
            await model.load(); XCTAssertNil(model.feedback); XCTAssertFalse(model.canContinue)
            await model.submit(); XCTAssertFalse(retried)
            await model.submit(retryFailed: true); XCTAssertTrue(retried)
        }
    }
    func testFlashcardRevealSelfAssessmentAndNoObjectiveAccuracy() async throws {
        let (auth, _) = try await WorkflowTests().make()
        for rating in FlashcardRating.allCases {
            let model = model(auth); var revealed = false; var saved: [String: Any]?
            Stub.handler = { request in
                if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/reveal/") { revealed = true; return (200, "{}") }
                if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/answer/") {
                    XCTAssertTrue(revealed)
                    let payload = self.body(request)["answer"] as! [String: String]
                    XCTAssertEqual(payload, ["rating": rating.rawValue])
                    saved = self.attempt(method: "self_assessment", payload: payload)
                    return (200, self.json(saved!))
                }
                return (200, self.session([self.exercise(type: "flashcard", attempt: saved, revealed: revealed)]))
            }
            await model.load(); await model.submit(rating: rating); XCTAssertNil(saved)
            await model.reveal(); XCTAssertEqual(model.row?.correct_answer?.displayText, "Real backend answer")
            await model.submit(rating: rating); XCTAssertNil(model.feedback?.is_correct); XCTAssertNil(model.feedback?.score)
        }
        let result = try LearningJSON.decoder().decode(SessionResult.self, from: Data(json(result(objective: false)).utf8))
        XCTAssertNil(result.objective_accuracy_percentage); XCTAssertNil(result.average_objective_score)
    }
    func testSkipCompleteAbandonResumeAndLogout() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = model(auth); var skipped = false
        Stub.handler = { request in
            if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/skip/") { skipped = true; return (200, "{}") }
            if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/complete/") { return (200, self.json(self.result())) }
            return (200, self.session([self.exercise(skipped: skipped)]))
        }
        await model.load(); await model.skip(); XCTAssertTrue(model.readyToComplete)
        var refreshed = false
        let observer = NotificationCenter.default.addObserver(forName: .revioLearningChanged, object: nil, queue: nil) { _ in refreshed = true }
        await model.finish(); NotificationCenter.default.removeObserver(observer)
        XCTAssertTrue(model.isCompleted); XCTAssertTrue(refreshed); XCTAssertEqual(model.result?.recall_updates?.count, 1)
        let resumed = self.model(auth)
        Stub.handler = { _ in (200, self.session([self.exercise(skipped: true)], status: "completed")) }
        await resumed.load(); XCTAssertTrue(resumed.isCompleted)
        let abandoned = self.model(auth)
        Stub.handler = { request in (200, request.httpMethod == "POST" ? self.json(self.result(status: "abandoned")) : self.session([self.exercise()])) }
        await abandoned.load(); await abandoned.finish(abandon: true); XCTAssertTrue(abandoned.isAbandoned)
        auth.clear(); XCTAssertNil(model.session); XCTAssertNil(resumed.result); XCTAssertNil(abandoned.result)
    }
    func testExerciseOutsideUnfinishedSessionResumesThatSession() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let answeredID = UUID()
        for selected in [UUID(), answeredID] {
            Stub.handler = { request in
                XCTAssertEqual(request.httpMethod, "GET")
                if request.url!.query?.contains("status=in_progress") == true {
                    return (200, self.json(["count": 1, "next": NSNull(), "results": [
                        ["id": self.sessionID.uuidString, "scope_type": "concept", "scope_id": self.conceptID.uuidString,
                         "session_type": "practice", "status": "in_progress"]
                    ]]))
                }
                return (200, self.session([self.exercise(attempt: self.attempt(), id: answeredID),
                                           self.exercise(position: 1)]))
            }
            let model = PracticeSessionModel(auth: auth, launch: .practice(.concept(conceptID)),
                                             preferredExercise: (selected, 3))
            await model.load()
            XCTAssertNil(model.error)
            XCTAssertEqual(model.session?.id, sessionID)
            XCTAssertEqual(model.current?.id, exerciseID)
            XCTAssertNil(model.feedback)
        }
    }
    func testOnlyFailedEvaluationsCanBeSkippedAfterSubmission() async throws {
        let (auth, _) = try await WorkflowTests().make()
        for state in ["failed", "processing", "pending", "completed"] {
            let model = model(auth), nextID = UUID()
            var skips = 0
            Stub.handler = { request in
                if request.httpMethod == "POST" {
                    XCTAssertTrue(request.url!.absoluteString.hasSuffix("/skip/"))
                    XCTAssertEqual(self.body(request)["exercise_id"] as? String, self.exerciseID.uuidString)
                    skips += 1
                    return (200, "{}")
                }
                return (200, self.session([self.exercise(attempt: self.attempt(status: state), skipped: skips > 0),
                                           self.exercise(position: 1, id: nextID)]))
            }
            await model.load()
            // Completed answers are resolved, so loading already moves past them.
            if state == "completed" { XCTAssertEqual(model.current?.id, nextID); continue }
            XCTAssertEqual(model.current?.id, exerciseID)
            await model.skip()
            XCTAssertEqual(skips, state == "failed" ? 1 : 0)
            guard state == "failed" else { continue }
            XCTAssertEqual(model.current?.id, nextID)
            XCTAssertFalse(model.failed)
            XCTAssertFalse(model.inputLocked)
            XCTAssertEqual(model.answer, "")
        }
    }
    func testValidationRejectionRetainsEditableDraftWithoutEvaluation() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = model(auth)
        Stub.handler = { request in
            if request.httpMethod == "POST" { return (400, "{\"answer\":[\"Answer is too long.\"]}") }
            return (200, self.session([self.exercise()]))
        }
        await model.load(); model.answer = "My explanation"; await model.submit()
        XCTAssertEqual(model.answer, "My explanation"); XCTAssertFalse(model.inputLocked)
        XCTAssertNil(model.feedback); XCTAssertNotNil(model.error)
    }
    func testConcurrentAnswerGuardAndUnknownStatusRecovery() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = model(auth)
        var posts = 0, saved: [String: Any]?
        Stub.handler = { request in
            if request.httpMethod == "POST" {
                posts += 1
                Thread.sleep(forTimeInterval: 0.03)
                saved = self.attempt()
                return (200, self.json(saved!))
            }
            return (200, self.session([self.exercise(attempt: saved)]))
        }
        await model.load(); model.answer = "My explanation"
        let first = Task { await model.submit() }
        let second = Task { await model.submit() }
        await first.value; await second.value
        XCTAssertEqual(posts, 1); XCTAssertNotNil(model.feedback)
        let unknown = self.model(auth)
        Stub.handler = { _ in (200, self.session([self.exercise(attempt: self.attempt(status: "future_status"))])) }
        await unknown.load(); XCTAssertTrue(unknown.needsRecovery); XCTAssertNotNil(unknown.error); XCTAssertNil(unknown.feedback)
    }
    func testUncertainCreationDoesNotRepeatPostAndCanRecover() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var posts = 0, found = false
        Stub.handler = { request in
            if request.httpMethod == "POST" { posts += 1; throw URLError(.timedOut) }
            if request.url!.query != nil {
                return (200, self.json(["count": found ? 1 : 0, "next": NSNull(), "results": found ? [["id": self.sessionID.uuidString, "scope_type": "concept", "scope_id": self.scopeID.uuidString, "session_type": "practice", "status": "in_progress"]] : []]))
            }
            return (200, self.session([self.exercise()]))
        }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.concept(scopeID)))
        await model.load(); await model.load(); XCTAssertEqual(posts, 1); XCTAssertNotNil(model.error)
        found = true; await model.load(); XCTAssertEqual(model.session?.id, sessionID); XCTAssertNil(model.error)
    }
    func testUncertainCreationCanBeRetriedOnceTheServerHadTimeToFinish() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var posts = 0
        Stub.handler = { request in
            if request.httpMethod == "POST" {
                posts += 1
                if posts == 1 { throw URLError(.timedOut) }
                return (201, self.session([self.exercise()]))
            }
            return (200, self.json(["count": 0, "next": NSNull(), "results": []]))
        }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.concept(scopeID)))
        await model.load(); await model.load(); XCTAssertEqual(posts, 1); XCTAssertNotNil(model.error)
        auth.uncertainPracticeScopes = auth.uncertainPracticeScopes.mapValues { $0.addingTimeInterval(-61) }
        await model.load()
        XCTAssertEqual(posts, 2); XCTAssertEqual(model.session?.id, sessionID); XCTAssertNil(model.error)
        XCTAssertTrue(auth.uncertainPracticeScopes.isEmpty)
    }
    func testUndeliveredCreationCanBeRetried() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var posts = 0
        Stub.handler = { request in
            if request.httpMethod == "POST" {
                posts += 1
                if posts == 1 { throw URLError(.cannotConnectToHost) }
                return (201, self.session([self.exercise()]))
            }
            return (200, self.json(["count": 0, "next": NSNull(), "results": []]))
        }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.concept(scopeID)))
        await model.load(); XCTAssertNotNil(model.error)
        await model.load(); XCTAssertNil(model.error)
        XCTAssertEqual(posts, 2); XCTAssertEqual(model.session?.id, sessionID)
    }
    func testQuietRefreshKeepsTheDraftAndNeverLocksInput() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = model(auth)
        Stub.handler = { _ in (200, self.session([self.exercise()])) }
        await model.load(); model.answer = "My draft"
        Stub.handler = { _ in Thread.sleep(forTimeInterval: 0.2); throw URLError(.timedOut) }
        let refresh = Task { await model.refreshQuietly() }
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(model.inputLocked); XCTAssertTrue(model.canContinue)
        await refresh.value
        XCTAssertEqual(model.answer, "My draft"); XCTAssertNil(model.error); XCTAssertFalse(model.inputLocked)
    }
    func testQuietRefreshNeverOverwritesANewerAnswer() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = model(auth)
        var saved: [String: Any]?, delaysNextRead = false
        Stub.handler = { request in
            if request.httpMethod == "POST" { saved = self.attempt(); return (200, self.json(saved!)) }
            let response = self.session([self.exercise(attempt: saved)])
            if delaysNextRead { delaysNextRead = false; Thread.sleep(forTimeInterval: 0.3) }
            return (200, response)
        }
        await model.load(); model.answer = "My explanation"
        delaysNextRead = true
        let refresh = Task { await model.refreshQuietly() }
        try await Task.sleep(for: .milliseconds(100))
        await model.submit(); XCTAssertNotNil(model.feedback)
        await refresh.value
        XCTAssertNotNil(model.feedback); XCTAssertTrue(model.inputLocked)
    }
    /// Serves one exercise-scoped session. `answered` is the state it is found in.
    private func serveSingleExercise(answered: Bool, log: @escaping (String) -> Void) {
        var saved: [String: Any]? = answered ? attempt() : nil
        var exists = answered
        Stub.handler = { request in
            let path = request.url!.path
            let single = { self.session([self.exercise(attempt: saved)]).replacingOccurrences(of: "\"concept\"", with: "\"exercise\"") }
            if request.httpMethod == "GET", request.url!.query != nil {
                return (200, self.json(["count": exists ? 1 : 0, "next": NSNull(), "results": exists ? [
                    ["id": self.sessionID.uuidString, "scope_type": "exercise", "scope_id": self.exerciseID.uuidString,
                     "session_type": "practice", "status": "in_progress"]] : []]))
            }
            if request.httpMethod == "GET" { return (200, single()) }
            if path.contains("/complete") { log("complete"); exists = false; return (200, self.json(self.result())) }
            if path.contains("/answer") { log("answer"); saved = self.attempt(); return (200, self.json(saved!)) }
            XCTAssertEqual(self.body(request)["scope_type"] as? String, "exercise")
            XCTAssertEqual(self.body(request)["scope_id"] as? String, self.exerciseID.uuidString)
            log("create"); saved = nil; exists = true
            return (201, single())
        }
    }
    func testSingleExerciseFinishesWithoutLeavingItsFeedback() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var calls: [String] = []
        serveSingleExercise(answered: false) { calls.append($0) }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.exercise(exerciseID)))
        await model.load()
        XCTAssertTrue(model.isSingleExercise)
        let early = await model.finishSingleExercise(); XCTAssertFalse(early)
        model.answer = "My explanation"; await model.submit()
        let finished = await model.finishSingleExercise(); XCTAssertTrue(finished)
        XCTAssertNotNil(model.feedback); XCTAssertFalse(model.isCompleted)
        XCTAssertEqual(calls, ["create", "answer", "complete"])
    }
    func testSingleExerciseKeepsFeedbackWhenSavingFails() async throws {
        let (auth, _) = try await WorkflowTests().make()
        serveSingleExercise(answered: false) { _ in }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.exercise(exerciseID)))
        await model.load(); model.answer = "My explanation"; await model.submit()
        Stub.handler = { _ in throw URLError(.notConnectedToInternet) }
        let finished = await model.finishSingleExercise()
        XCTAssertFalse(finished); XCTAssertNotNil(model.error); XCTAssertNotNil(model.feedback); XCTAssertFalse(model.isLoading)
    }
    func testSingleExerciseSavedDuringItsFeedbackClosesWithoutAnotherRequest() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var calls: [String] = []
        serveSingleExercise(answered: false) { calls.append($0) }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.exercise(exerciseID)))
        await model.load(); model.answer = "My explanation"; await model.submit()
        model.startSavingSingleExercise(); model.startSavingSingleExercise()
        // Coming back to the app must not replace the feedback with the results page.
        await model.refreshQuietly()
        XCTAssertNotNil(model.feedback); XCTAssertFalse(model.isCompleted)
        let finished = await model.finishSingleExercise(); XCTAssertTrue(finished)
        XCTAssertEqual(calls, ["create", "answer", "complete"]); XCTAssertFalse(model.isClosing)
    }
    func testSingleExerciseRecoversWhenTheEarlySaveFailed() async throws {
        let (auth, _) = try await WorkflowTests().make()
        serveSingleExercise(answered: false) { _ in }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.exercise(exerciseID)))
        await model.load(); model.answer = "My explanation"; await model.submit()
        let working = Stub.handler
        var saves = 0
        Stub.handler = { request in
            saves += 1
            if saves == 1 { throw URLError(.networkConnectionLost) }
            return try working!(request)
        }
        model.startSavingSingleExercise()
        let finished = await model.finishSingleExercise()
        XCTAssertTrue(finished); XCTAssertEqual(saves, 2); XCTAssertNil(model.error)
    }
    func testFeedbackNeedsOnlyTheAnswerRequest() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let second = UUID()
        Stub.handler = { _ in (200, self.session([self.exercise(), self.exercise(position: 1, id: second)])) }
        let model = model(auth)
        await model.load()
        var requests: [String] = []
        Stub.handler = { request in
            requests.append(request.url!.lastPathComponent)
            return (200, self.json(self.attempt()))
        }
        model.answer = "My explanation"; await model.submit()
        XCTAssertEqual(requests, ["answer"]); XCTAssertNotNil(model.feedback); XCTAssertEqual(model.progress, 0.5)
        model.continueAfterFeedback()
        XCTAssertEqual(model.current?.id, second)
        await model.skip()
        XCTAssertEqual(requests, ["answer", "skip"]); XCTAssertTrue(model.readyToComplete)
    }
    func testAnsweredSingleExerciseIsFinishedBeforeStartingOver() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var calls: [String] = []
        serveSingleExercise(answered: true) { calls.append($0) }
        let model = PracticeSessionModel(auth: auth, launch: .practice(.exercise(exerciseID)))
        await model.load()
        XCTAssertEqual(calls, ["complete", "create"])
        XCTAssertNil(model.error); XCTAssertNil(model.feedback); XCTAssertEqual(model.current?.id, exerciseID)
    }
}
