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

    func testSlowXPDoesNotHoldTheLaunchScreen() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        respond()
        Stub.delay = { $0.url!.absoluteString.hasSuffix("/api/progress/") ? 1 : 0 }
        defer { Stub.delay = nil }
        await model.loadForLaunch(grace: .zero)
        XCTAssertTrue(model.loaded); XCTAssertTrue(model.loading, "XP is still on its way")
        await model.refreshAll()
        XCTAssertFalse(model.loading)
    }

    func testRefreshingDuringARefreshWaitsForNewData() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        respond(delay: 0.05)
        let first = Task { await model.refreshAll() }
        while !model.loading { await Task.yield() }
        await model.refreshAll()
        XCTAssertTrue(model.loaded); XCTAssertFalse(model.loading)
        await first.value
    }

    // MARK: - Sections

    private func exercise(_ id: UUID = UUID(), concept: UUID, subject: String, due: Bool = false) throws -> HomeExercise {
        let data = fixture.json(["id": id.uuidString, "concept_id": concept.uuidString, "exercise_type": "active_recall",
                                 "question": "Question", "difficulty": "easy", "content": [String: Any]()])
        return HomeExercise(exercise: try JSONDecoder().decode(Exercise.self, from: Data(data.utf8)), sourceTitle: subject,
                            isAvailableNow: due, conceptTitle: concept.uuidString, subjectTitle: subject)
    }

    func testSectionsGroupConceptsBySubject() throws {
        let (first, second, third) = (UUID(), UUID(), UUID())
        let model = ExerciseHomeModel(samples: [
            try exercise(concept: first, subject: "Biology"),
            try exercise(concept: second, subject: "Physics", due: true),
            try exercise(concept: third, subject: "Biology")
        ])
        let sections = model.sections
        XCTAssertEqual(sections.map(\.title), ["Biology", "Physics"])
        XCTAssertEqual(sections.map(\.number), [1, 2])
        XCTAssertEqual(sections.map { $0.concepts.map(\.id) }, [[first, third], [second]])
        XCTAssertEqual(sections.flatMap(\.concepts).map(\.palette), [.blue, .coral, .purple])
    }

    func testTaglinesStayPutAndDifferBetweenSections() {
        let count = SectionTaglines.all.count
        let lines = (1...count).map(SectionTaglines.line(forSection:))
        XCTAssertEqual(Set(lines), Set(SectionTaglines.all)); XCTAssertEqual(Set(lines).count, count)
        XCTAssertEqual(lines, (1...count).map(SectionTaglines.line(forSection:)))
        XCTAssertEqual(SectionTaglines.line(forSection: count + 1), lines[0])
    }

    func testCurrentConceptIsFirstUnfinishedUntilAReviewIsDue() throws {
        let (first, second, third) = (UUID(), UUID(), UUID())
        let done = UUID()
        let samples = [
            try exercise(done, concept: first, subject: "Biology"),
            try exercise(concept: second, subject: "Biology"),
            try exercise(concept: third, subject: "Biology")
        ]
        let model = ExerciseHomeModel(samples: samples, completedExerciseIDs: [done])
        let section = try XCTUnwrap(model.sections.first)
        XCTAssertEqual(section.completedCount, 1)
        XCTAssertEqual(model.currentConceptID(in: section), second)
        let path = section.path(currentID: second)
        XCTAssertEqual(path.reached.map(\.id), [first, second]); XCTAssertEqual(path.upcoming.map(\.id), [third])

        var due = samples
        due[2].isAvailableNow = true
        let dueModel = ExerciseHomeModel(samples: due, completedExerciseIDs: [done])
        XCTAssertEqual(dueModel.currentConceptID(in: try XCTUnwrap(dueModel.sections.first)), third)
    }

    func testFinishedSectionHasNoCurrentConcept() throws {
        let done = UUID()
        let model = ExerciseHomeModel(samples: [try exercise(done, concept: UUID(), subject: "Biology")],
                                      completedExerciseIDs: [done])
        let section = try XCTUnwrap(model.sections.first)
        XCTAssertNil(model.currentConceptID(in: section))
        XCTAssertTrue(section.path(currentID: nil).upcoming.isEmpty)
        XCTAssertEqual(model.action(for: section.concepts[0]), .practiceAgain)
    }

    func testActionReviewsDueConceptsAndStartsOthers() throws {
        let model = ExerciseHomeModel(samples: [
            try exercise(concept: UUID(), subject: "Biology", due: true),
            try exercise(concept: UUID(), subject: "Biology")
        ])
        let concepts = try XCTUnwrap(model.sections.first).concepts
        XCTAssertEqual(concepts.map(model.action), [.review, .start])
    }

    func testActionResumesASavedSession() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        let (exerciseID, conceptID, sessionID) = (UUID(), UUID(), UUID())
        let entry: [String: Any] = [
            "exercise": ["id": exerciseID.uuidString, "concept_id": conceptID.uuidString, "exercise_type": "active_recall",
                         "question": "Question", "difficulty": "easy", "content": [String: Any]()],
            "source_title": "Notes", "concept_title": "Cells", "subject_title": "Biology", "subject_id": UUID().uuidString
        ]
        let session: [String: Any] = ["session_id": sessionID.uuidString, "exercise_id": exerciseID.uuidString,
                                      "total_exercises": 5, "remaining_exercises": 2]
        Stub.handler = { request in
            let path = request.url!.path
            if path.contains("home/progress") {
                return (200, self.fixture.json(["completed_exercise_ids": [], "sessions": [session]]))
            }
            return (200, self.recalls.page(path.contains("home/catalog") ? [entry] : []))
        }
        await model.refreshAll()
        let concept = try XCTUnwrap(model.sections.first?.concepts.first)
        XCTAssertEqual(model.action(for: concept), .resume(sessionID: sessionID, remainingExercises: 2))
    }
}
