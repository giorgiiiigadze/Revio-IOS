import XCTest
@testable import RevioCore

/// Opt in with scripts/practice_integration_check.py. Uses a disposable Django user and mocked AI.
@MainActor
final class LiveLearningTests: XCTestCase {
    struct Fixture: Decodable { let origin: String; let email: String; let password: String; let source: UUID; let subject: UUID; let topic: UUID; let concept: UUID; let dueConcept: UUID }
    func resolve(_ model: PracticeSessionModel) async throws -> Set<String> {
        var types = Set<String>()
        while let current = model.current {
            types.insert(current.exercise_type)
            switch current.content {
            case .multipleChoice: model.answer = "1"; await model.submit()
            case .fillInBlank: model.answer = "chain"; await model.submit()
            case .activeRecall: model.answer = "An explanation of the chain rule"; await model.submit()
            case .flashcard:
                await model.reveal(); XCTAssertEqual(model.row?.correct_answer?.displayText, "A concise answer")
                await model.submit(rating: .good)
            default: XCTFail("Unexpected fixture content"); return types
            }
            XCTAssertNil(model.error)
            guard let feedback = model.feedback else { throw APIError(status: 0, message: model.error ?? "Missing feedback") }
            XCTAssertFalse(feedback.feedback.isEmpty)
            model.continueAfterFeedback()
        }
        return types
    }
    func testActualDjangoLearningLifecycle() async throws {
        guard let path = ProcessInfo.processInfo.environment["REVIO_LIVE_FIXTURE"] else { throw XCTSkip("Run the disposable Django integration harness to enable this check.") }
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let auth = AuthService(baseURL: URL(string: fixture.origin)!)
        defer { auth.clear() }
        try await auth.login(email: fixture.email, password: fixture.password)
        let profile = try await auth.me(); XCTAssertEqual(profile.email, fixture.email)
        let source = try await KnowledgeService(auth: auth).source(fixture.source)
        XCTAssertEqual(source.exercise_status, "completed")
        let recalls = RecallService(auth: auth)
        let before = try await recalls.summary(); XCTAssertGreaterThan(before.available_now_count, 0)
        let model = PracticeSessionModel(auth: auth, launch: .practice(.source(fixture.source)))
        await model.load(); XCTAssertNil(model.error)
        let id = try XCTUnwrap(model.session?.id)
        let resumed = PracticeSessionModel(auth: auth, launch: .resume(id))
        await resumed.load(); XCTAssertEqual(resumed.current?.id, model.current?.id)
        let types = try await resolve(resumed)
        XCTAssertEqual(types, ["multiple_choice", "fill_in_blank", "flashcard", "active_recall"])
        await resumed.finish(); XCTAssertNil(resumed.error); XCTAssertTrue(resumed.isCompleted)
        XCTAssertEqual(resumed.result?.objective_answer_count, 3)
        XCTAssertEqual(resumed.result?.correct_answers, 3)
        XCTAssertEqual(resumed.result?.flashcard_ratings["good"], 1)
        XCTAssertEqual(resumed.result?.recall_updates?.count, 1)
        // Three correct answers, one of them the bonus question.
        XCTAssertNotNil(resumed.session?.bonusExerciseID)
        XCTAssertEqual(resumed.result?.xp?.earned, 3 + BonusXP.amount)
        let xpTotal = try await PracticeService(auth: auth).xpTotal()
        XCTAssertEqual(xpTotal, resumed.result?.xp?.total)
        XCTAssertEqual(resumed.result?.streak?.extended, true)
        let streakModel = StreakModel(auth: auth); await streakModel.refresh(month: .now)
        XCTAssertFalse(streakModel.summaryFailed); XCTAssertFalse(streakModel.monthFailed)
        XCTAssertEqual(streakModel.summary?.current_streak, 1); XCTAssertEqual(streakModel.summary?.studied_today, true)
        XCTAssertEqual(streakModel.kinds(in: .now), [RecallService.day(.now): .studied])
        let week = try await StreakService(auth: auth).week(containing: XCTUnwrap(resumed.result?.completed_at))
        XCTAssertEqual(week.days.filter { $0.kind == .studied }.map(\.isToday), [true])
        let restored = PracticeSessionModel(auth: auth, launch: .resume(id))
        await restored.load(); XCTAssertTrue(restored.isCompleted)
        let state = try await recalls.concept(fixture.concept); XCTAssertNotNil(state.recall_state)
        let history = try await recalls.history(fixture.concept); XCTAssertEqual(history.count, 1)
        let due = try await recalls.due(subject: fixture.subject)
        XCTAssertTrue(due.contains { $0.concept_id == fixture.dueConcept })
        let calendar = try await recalls.schedule(start: .now, end: .now, subject: fixture.subject)
        XCTAssertFalse(calendar.days.isEmpty)
        let schedule = RecallScheduleModel(auth: auth); await schedule.refresh(); XCTAssertNil(schedule.error)
        XCTAssertFalse(schedule.completed.isEmpty)
        // Exercise the actual all-scope compact history response, which serializes null as "None".
        let all = try await recalls.create(.all, request: UUID())
        let openSessions = try await PracticeService(auth: auth).history()
        XCTAssertTrue(openSessions.contains { $0.id == all.id && $0.scope_id == nil })
        let allModel = PracticeSessionModel(auth: auth, launch: .recall(.all))
        await allModel.load(); XCTAssertNil(allModel.error); XCTAssertEqual(allModel.session?.id, all.id)
        let activeDashboard = RecallDashboardModel(auth: auth)
        await activeDashboard.refresh(); XCTAssertNil(activeDashboard.error)
        await allModel.finish(abandon: true); XCTAssertTrue(allModel.isAbandoned)
        let recall = PracticeSessionModel(auth: auth, launch: .recall(.concept(fixture.dueConcept)))
        await recall.load(); XCTAssertNil(recall.error)
        let old = try await recalls.concept(fixture.dueConcept).recall_state?.next_review_at
        _ = try await resolve(recall)
        await recall.finish(); XCTAssertTrue(recall.isCompleted); XCTAssertNil(recall.error)
        XCTAssertEqual(recall.result?.streak?.extended, false)
        let new = try await recalls.concept(fixture.dueConcept).recall_state?.next_review_at
        XCTAssertGreaterThan(try XCTUnwrap(new), try XCTUnwrap(old))
        let dashboard = RecallDashboardModel(auth: auth); await dashboard.refresh(); XCTAssertNil(dashboard.error)
        XCTAssertGreaterThan(dashboard.summary?.completed_today_count ?? 0, 0)
        try await auth.refresh(); _ = try await auth.me()
        try await auth.logout()
        XCTAssertNil(resumed.session); XCTAssertNil(dashboard.summary); XCTAssertTrue(schedule.completed.isEmpty)
    }
}
