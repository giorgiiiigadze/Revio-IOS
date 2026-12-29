import XCTest
@testable import RevioCore

@MainActor
final class RecallTests: XCTestCase {
    let fixture = PersistentPracticeTests()
    func state(id: UUID = UUID(), due: Date = .now, subject: UUID = UUID()) -> [String: Any] {
        ["id": id.uuidString, "concept_id": fixture.conceptID.uuidString, "concept_title": "Concept", "subject": ["id": subject.uuidString, "title": "Subject"], "topic": ["id": UUID().uuidString, "title": "Topic"], "last_reviewed_at": NSNull(), "next_review_at": ISO8601DateFormatter().string(from: due), "review_count": 1]
    }
    func page(_ rows: [[String: Any]], next: Any = NSNull()) -> String { fixture.json(["count": rows.count, "next": next, "results": rows]) }
    func summary(available: Int = 0, later: Int = 0) -> String {
        fixture.json(["overdue_count": available, "due_today_count": later, "available_now_count": available, "upcoming_count": 0,
                      "completed_today_count": 0, "next_recall_at": later > 0 ? "2026-12-06T12:01:00Z" : NSNull(), "timezone": TimeZone.current.identifier])
    }
    func testAllRecallHistoryAcceptsDjangoNoneSentinelAndResumesWithoutCreating() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var data = try JSONSerialization.jsonObject(with: Data(fixture.session([fixture.exercise()]).utf8)) as! [String: Any]
        data["scope_type"] = "all"; data["scope_id"] = NSNull(); data["session_type"] = "recall"
        let detail = fixture.json(data)
        var posts = 0
        Stub.handler = { request in
            if request.httpMethod == "POST" { posts += 1; return (500, "{}") }
            if request.url!.query != nil {
                return (200, self.page([["id": self.fixture.sessionID.uuidString, "scope_type": "all", "scope_id": "None", "session_type": "recall", "status": "in_progress"]]))
            }
            return (200, detail)
        }
        let history = try await PracticeService(auth: auth).history()
        XCTAssertEqual(history.count, 1); XCTAssertNil(history.first?.scope_id)
        let model = PracticeSessionModel(auth: auth, launch: .recall(.all))
        await model.load(); XCTAssertNil(model.error); XCTAssertEqual(model.session?.id, fixture.sessionID)
        XCTAssertEqual(posts, 0)
        for scopeID: Any in [NSNull(), "None"] {
            let row = fixture.json(["id": fixture.sessionID.uuidString, "scope_type": "all", "scope_id": scopeID, "session_type": "recall", "status": "in_progress"])
            XCTAssertNil(try LearningJSON.decoder().decode(SessionHistory.self, from: Data(row.utf8)).scope_id)
        }
        let malformed = fixture.json(["id": fixture.sessionID.uuidString, "scope_type": "concept", "scope_id": "None", "session_type": "recall", "status": "in_progress"])
        XCTAssertThrowsError(try LearningJSON.decoder().decode(SessionHistory.self, from: Data(malformed.utf8)))
    }
    func testConceptRecallRoutesUseDjangoLowercaseUUIDs() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let id = UUID(uuidString: "ABCDEFAB-ABCD-ABCD-ABCD-ABCDEFABCDEF")!
        Stub.handler = { request in
            let path = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path
            XCTAssertTrue(path.contains(id.uuidString.lowercased()))
            if path.hasSuffix("/history/") { return (200, self.page([])) }
            return (200, self.fixture.json(["status": "not_started", "concept_id": id.uuidString, "recall_state": NSNull()]))
        }
        _ = try await RecallService(auth: auth).concept(id)
        _ = try await RecallService(auth: auth).history(id)
    }
    func testSummaryEmptyFutureAndAvailableStates() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = RecallDashboardModel(auth: auth)
        for (available, later) in [(0, 0), (0, 1), (2, 1)] {
            Stub.handler = { request in
                if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.contains("summary") { return (200, self.summary(available: available, later: later)) }
                return (200, self.page([]))
            }
            await model.refresh(); XCTAssertNil(model.error)
            XCTAssertEqual(model.summary?.available_now_count, available)
            XCTAssertEqual(model.summary?.hasHistory, available + later > 0)
        }
        auth.clear(); XCTAssertNil(model.summary); XCTAssertTrue(model.due.isEmpty); XCTAssertTrue(model.sessions.isEmpty)
    }
    func testTimezoneDSTAndDateRangeFilters() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let service = RecallService(auth: auth), subject = UUID()
        let zone = TimeZone(identifier: "America/New_York")!
        let instant = ISO8601DateFormatter().date(from: "2026-03-08T04:30:00Z")!
        XCTAssertEqual(RecallService.day(instant, timezone: zone), "2026-03-07")
        let query = service.query(subject: subject, start: instant, end: instant.addingTimeInterval(86400), timezone: zone)
        let parts = URLComponents(string: query)!.queryItems!
        XCTAssertTrue(parts.contains(URLQueryItem(name: "timezone", value: "America/New_York")))
        XCTAssertTrue(parts.contains(URLQueryItem(name: "subject_id", value: subject.uuidString)))
        XCTAssertTrue(parts.contains(URLQueryItem(name: "start_date", value: "2026-03-07")))
        XCTAssertTrue(parts.contains(URLQueryItem(name: "end_date", value: "2026-03-09")))
        Stub.handler = { request in
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!
            XCTAssertTrue(query.contains(URLQueryItem(name: "timezone", value: TimeZone.current.identifier)))
            XCTAssertTrue(query.contains(URLQueryItem(name: "subject_id", value: subject.uuidString)))
            return (200, self.page([self.state()]))
        }
        let due = try await service.due(subject: subject); XCTAssertEqual(due.count, 1)
        let upcoming = try await service.upcoming(subject: subject, start: instant, end: instant); XCTAssertEqual(upcoming.count, 1)
    }
    func testRecallCreationUsesStableRequestIDAfterLostResponse() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = PracticeSessionModel(auth: auth, launch: .recall(.concept(fixture.conceptID)))
        var requests: [String] = []
        Stub.handler = { request in
            if request.httpMethod == "GET" { return (200, self.page([])) }
            XCTAssertEqual(URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path, "/api/recalls/sessions/")
            let body = self.fixture.body(request)
            XCTAssertEqual(body["scope_type"] as? String, "concept")
            XCTAssertEqual(body["scope_id"] as? String, self.fixture.conceptID.uuidString)
            requests.append(body["request_id"] as! String)
            if requests.count == 1 { throw URLError(.timedOut) }
            return (200, self.fixture.session([self.fixture.exercise()]))
        }
        await model.load(); XCTAssertNotNil(model.error)
        await model.load(); XCTAssertNil(model.error); XCTAssertEqual(requests.count, 2); XCTAssertEqual(requests[0], requests[1])
    }
    func testReviewOfOneExerciseAsksForItAndSkipsSavedReviewsOfOthers() async throws {
        let tapped = UUID()
        for savedExercise in [fixture.exerciseID, tapped] {
            let (auth, _) = try await WorkflowTests().make()
            let model = PracticeSessionModel(auth: auth, launch: .recall(.exercise(tapped, concept: fixture.conceptID)))
            var posts = 0
            Stub.handler = { request in
                if request.httpMethod == "POST" {
                    posts += 1
                    let body = self.fixture.body(request)
                    XCTAssertEqual(body["scope_type"] as? String, "concept")
                    XCTAssertEqual(body["scope_id"] as? String, self.fixture.conceptID.uuidString)
                    XCTAssertEqual(body["exercise_id"] as? String, tapped.uuidString)
                    return (200, self.fixture.session([self.fixture.exercise(id: tapped)]))
                }
                if request.url!.query != nil {
                    return (200, self.page([["id": self.fixture.sessionID.uuidString, "scope_type": "concept",
                                             "scope_id": self.fixture.conceptID.uuidString, "session_type": "recall", "status": "in_progress"]]))
                }
                return (200, self.fixture.session([self.fixture.exercise(id: savedExercise)]))
            }
            await model.load()
            XCTAssertNil(model.error)
            XCTAssertEqual(model.current?.id, tapped)
            XCTAssertEqual(posts, savedExercise == tapped ? 0 : 1)
        }
    }
    func testCalendarUsesCountsAndActualCompletedSessionSnapshots() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = RecallScheduleModel(auth: auth)
        model.date = ISO8601DateFormatter().date(from: "2026-12-06T12:00:00Z")!
        let date = RecallService.day(model.date)
        Stub.handler = { request in
            let path = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path
            if path.hasSuffix("/schedule/") { return (200, self.fixture.json(["timezone": TimeZone.current.identifier, "days": [["date": date, "recall_count": 2]]])) }
            if path.hasSuffix("/subjects/") { return (200, self.page([])) }
            if path.hasSuffix("/sessions/") { return (200, self.fixture.json(["count": 1, "next": NSNull(), "results": [["id": self.fixture.sessionID.uuidString, "results": self.fixture.result()]]])) }
            if path.hasSuffix("/due/") { return (200, self.page([self.state(due: model.date)])) }
            return (200, self.page([]))
        }
        await model.refresh(); XCTAssertNil(model.error)
        XCTAssertEqual(model.days.first?.recall_count, 2); XCTAssertEqual(model.scheduled.count, 1); XCTAssertEqual(model.completed.count, 1)
        auth.clear(); XCTAssertTrue(model.days.isEmpty); XCTAssertTrue(model.scheduled.isEmpty); XCTAssertTrue(model.completed.isEmpty)
    }
    func testMinuteScaleAvailabilityRefreshAndErrorPreservesDashboard() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = RecallDashboardModel(auth: auth)
        var available = false
        Stub.handler = { request in (200, URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.contains("summary") ? self.summary(available: available ? 1 : 0, later: 1) : self.page([])) }
        await model.refresh(); XCTAssertEqual(model.summary?.available_now_count, 0)
        available = true; await model.refresh(); XCTAssertEqual(model.summary?.available_now_count, 1)
        Stub.handler = { _ in (503, "{\"detail\":\"Private stack trace\"}") }
        await model.refresh(); XCTAssertNotNil(model.error); XCTAssertFalse(model.error!.contains("Private")); XCTAssertEqual(model.summary?.available_now_count, 1)
    }
    func testConceptStateHistoryPaginationAndUnauthenticatedCleanup() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let service = RecallService(auth: auth), id = UUID()
        var pageCount = 0
        Stub.handler = { request in
            if URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/recall/") {
                return (200, self.fixture.json(["status": "not_started", "concept_id": id.uuidString, "recall_state": NSNull()]))
            }
            pageCount += 1
            return (200, self.page([["id": UUID().uuidString, "concept_id": id.uuidString, "concept_title": "Concept", "rating": "good", "reviewed_at": "2026-12-06T10:00:00Z", "next_due_at": "2026-12-07T10:00:00Z"]], next: pageCount == 1 ? "\(auth.baseURL)/api/concepts/\(id)/recall/history/?page=2" : NSNull()))
        }
        let concept = try await service.concept(id); XCTAssertNil(concept.recall_state)
        let history = try await service.history(id); XCTAssertEqual(history.count, 2)
        Stub.handler = { _ in (401, "{}") }
        do { _ = try await service.summary(); XCTFail() } catch {}
        XCTAssertFalse(auth.hasSession)
    }
    func testScheduleFollowsTodayPastMidnightButKeepsChosenDate() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now)!
        let following = RecallScheduleModel(auth: auth)
        following.followToday(now: tomorrow)
        XCTAssertEqual(following.date, tomorrow)
        let browsing = RecallScheduleModel(auth: auth)
        browsing.date = Calendar.current.date(byAdding: .weekOfYear, value: 2, to: .now)!
        let chosen = browsing.date
        browsing.followToday(now: tomorrow)
        XCTAssertEqual(browsing.date, chosen)
    }
}
