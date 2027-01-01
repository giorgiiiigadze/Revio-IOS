import XCTest
@testable import RevioCore

@MainActor
final class ToastTests: XCTestCase {
    private let fixture = PersistentPracticeTests()
    private let recalls = RecallTests()

    func testPassingToastsGoAheadOfAProblemThatStays() {
        let center = ToastCenter()
        center.show(.offline)
        center.show(.levelReached(3))
        center.show(.conceptDeleted)
        XCTAssertEqual(center.current?.topic, .brain)
        center.dismiss(center.current!.id)
        XCTAssertEqual(center.current?.topic, .deletion)
        center.dismiss(center.current!.id)
        XCTAssertEqual(center.current?.topic, .refresh)
        center.dismiss(.refresh)
        XCTAssertNil(center.current)
    }

    func testANewerToastReplacesOneAboutTheSameThing() {
        let center = ToastCenter()
        center.show(.offline)
        center.show(.refreshFailed("Couldn’t update reviews"))
        XCTAssertEqual(center.waiting.map(\.title), ["Couldn’t update reviews"])
    }

    func testReviewToastOpensOneConceptOrAllOfThem() {
        let one = DueConcept(id: UUID(), title: "Pooling Layers"), two = DueConcept(id: UUID(), title: "Kernels")
        XCTAssertNil(Toast.reviewsDue([]))
        XCTAssertEqual(Toast.reviewsDue([one])?.title, "Pooling Layers is due")
        XCTAssertEqual(Toast.reviewsDue([one])?.button?.action, .review(.concept(one.id)))
        XCTAssertEqual(Toast.reviewsDue([one, two])?.title, "2 reviews are due")
        XCTAssertEqual(Toast.reviewsDue([one, two])?.button?.action, .review(.all))
    }

    func testOnlyReviewsThatBecomeDueLaterAreNew() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        var due = [recalls.state(due: .now.addingTimeInterval(-60))]
        Stub.handler = { request in
            let path = request.url!.path
            if path.contains("home/progress") {
                return (200, self.fixture.json(["completed_exercise_ids": [], "sessions": []]))
            }
            return (200, self.recalls.page(path.contains("recalls/due") ? due : []))
        }
        await model.refreshAll()
        XCTAssertEqual(model.dueConceptIDs.count, 1); XCTAssertTrue(model.newlyDue.isEmpty)

        due = []
        await model.refreshAll()
        XCTAssertTrue(model.newlyDue.isEmpty)

        due = [recalls.state(due: .now.addingTimeInterval(-1))]
        await model.refreshAll()
        XCTAssertEqual(model.newlyDue.count, 1)
        await model.refreshAll()
        XCTAssertTrue(model.newlyDue.isEmpty)
    }

    func testAFailedSubmissionIsReported() async throws {
        let (_, model) = try await WorkflowTests().make()
        Stub.handler = { _ in (500, "{}") }
        model.text = "Notes"
        await model.submit()
        XCTAssertNotNil(model.lastOutcome); XCTAssertNil(model.lastOutcome?.conceptCount)
    }

    func testOnlyAMissingConnectionCountsAsOffline() {
        XCTAssertTrue(PageLoadFailure(URLError(.notConnectedToInternet)).isOffline)
        XCTAssertFalse(PageLoadFailure(URLError(.timedOut)).isOffline)
        XCTAssertFalse(PageLoadFailure(APIError(status: 503, message: "")).isOffline)
    }
}
