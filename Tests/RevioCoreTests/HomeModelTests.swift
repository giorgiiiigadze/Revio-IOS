import XCTest
@testable import RevioCore

@MainActor
final class HomeModelTests: XCTestCase {
    private let fixture = PersistentPracticeTests()
    private let recalls = RecallTests()

    private func respond(due: [[String: Any]] = [], upcoming: [[String: Any]] = [], delay: TimeInterval = 0) {
        Stub.handler = { request in
            if delay > 0 { Thread.sleep(forTimeInterval: delay) }
            let path = request.url!.path
            if path.contains("home/progress") {
                return (200, self.fixture.json(["completed_exercise_ids": [], "sessions": []]))
            }
            if path.contains("recalls/due") { return (200, self.recalls.page(due)) }
            if path.contains("recalls/upcoming") { return (200, self.recalls.page(upcoming)) }
            return (200, self.recalls.page([]))
        }
    }

    func testDueRecallCountsAsScheduledEvenWithNothingUpcoming() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        respond()
        await model.refreshAll()
        XCTAssertTrue(model.loaded); XCTAssertFalse(model.hasScheduledRecalls)
        respond(due: [recalls.state(due: .now.addingTimeInterval(-60))])
        await model.refreshAll()
        XCTAssertTrue(model.upcomingReviews.isEmpty); XCTAssertTrue(model.hasScheduledRecalls)
    }

    func testRefreshFinishesWhenTheScreenThatStartedItGoesAway() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        respond(delay: 0.05)
        let screen = Task { await model.refreshAll(force: false) }
        while !model.loading { await Task.yield() }
        screen.cancel()
        await screen.value
        XCTAssertTrue(model.loaded); XCTAssertNil(model.error); XCTAssertFalse(model.loading)
    }
}
