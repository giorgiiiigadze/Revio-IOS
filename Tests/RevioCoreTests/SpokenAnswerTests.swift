import XCTest
@testable import RevioCore

private actor FakeListener: SpeechListening {
    private let problem: SpeechProblem?
    private let ignoresStop: Bool
    private let events: AsyncThrowingStream<SpeechEvent, any Error>
    nonisolated let output: AsyncThrowingStream<SpeechEvent, any Error>.Continuation
    private(set) var isCancelled = false

    init(problem: SpeechProblem? = nil, ignoresStop: Bool = false) {
        self.problem = problem
        self.ignoresStop = ignoresStop
        (events, output) = AsyncThrowingStream.makeStream()
    }
    func start(hints: [String]) throws -> AsyncThrowingStream<SpeechEvent, any Error> {
        if let problem { throw problem }
        return events
    }
    func stop() { if !ignoresStop { output.finish() } }
    func cancel() { isCancelled = true; output.finish() }
}

@MainActor
final class SpokenAnswerTests: XCTestCase {
    private var answer = ""

    private func wait(_ condition: @MainActor () async -> Bool, line: UInt = #line) async {
        for _ in 0..<400 {
            if await condition() { return }
            try? await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("Timed out", line: line)
    }
    private func listen(_ listener: FakeListener, draft: String = "", timeout: Duration = .seconds(3)) async -> SpokenAnswerModel {
        answer = draft
        let model = SpokenAnswerModel(finishTimeout: timeout) { listener }
        model.start(draft: draft) { self.answer = $0 }
        await wait { model.phase == .listening }
        return model
    }

    func testSpokenWordsAreAddedToTheDraft() {
        XCTAssertEqual(SpokenAnswer.adding(" Plants make sugar", to: ""), "Plants make sugar")
        XCTAssertEqual(SpokenAnswer.adding("and oxygen", to: "Sugar"), "Sugar and oxygen")
        XCTAssertEqual(SpokenAnswer.adding("and oxygen", to: "Sugar\n"), "Sugar\nand oxygen")
        XCTAssertEqual(SpokenAnswer.adding("  ", to: "Sugar"), "Sugar")
        XCTAssertEqual(SpokenAnswer.join("Sugar", ", oxygen"), "Sugar, oxygen")
    }

    func testLengthLimitCutsOnlySpokenWords() {
        XCTAssertEqual(SpokenAnswer.adding("oxygen", to: "Sugar", maxLength: 8), "Sugar ox")
        XCTAssertEqual(SpokenAnswer.adding("oxygen", to: "Sugar and", maxLength: 5), "Sugar and")
        XCTAssertTrue(SpokenAnswer.isFull("Sugar", maxLength: 5))
    }

    func testHintsAreTheLongerWordsOfTheQuestion() {
        XCTAssertEqual(SpokenAnswer.hints(from: "What does the Calvin cycle do in the cycle?"), ["Calvin", "cycle"])
    }

    func testStoppingWaitsForTheLastWords() async {
        let listener = FakeListener()
        let model = await listen(listener, draft: "First")
        listener.output.yield(.heard("plants"))
        await wait { self.answer == "First plants" }
        listener.output.yield(.heard("plants grow"))
        model.stop()
        XCTAssertEqual(model.phase, .finishing)
        await wait { model.phase == .idle }
        XCTAssertEqual(answer, "First plants grow")
        XCTAssertNil(model.problem)
        let cancelled = await listener.isCancelled
        XCTAssertTrue(cancelled)
    }

    func testCancellingKeepsWordsAndIgnoresLateOnes() async {
        let listener = FakeListener()
        let model = await listen(listener)
        listener.output.yield(.heard("plants"))
        await wait { self.answer == "plants" }
        listener.output.yield(.heard("plants changed"))
        model.cancel()
        XCTAssertEqual(model.phase, .idle)
        await wait { await listener.isCancelled }
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(answer, "plants")
        XCTAssertNil(model.problem)
    }

    func testTheMicrophoneTurnsOffAtTheLengthLimit() async {
        let listener = FakeListener()
        let model = await listen(listener)
        listener.output.yield(.heard(String(repeating: "a", count: SpokenAnswer.maxLength + 50)))
        await wait { model.phase == .idle }
        XCTAssertEqual(answer.count, SpokenAnswer.maxLength)
    }

    func testProblemsAreShownAndCanBeRetried() async {
        var listeners = [FakeListener(problem: .microphoneDenied), FakeListener()]
        let model = SpokenAnswerModel { listeners.removeFirst() }
        model.start(draft: "") { _ in }
        await wait { model.phase == .idle }
        XCTAssertEqual(model.problem, .microphoneDenied)
        model.start(draft: "") { _ in }
        XCTAssertNil(model.problem)
        await wait { model.phase == .listening }
        model.stop()
        await wait { model.phase == .idle }
        XCTAssertEqual(model.problem, .nothingHeard)
    }

    func testARecognizerThatNeverFinishesIsCutOff() async {
        let model = await listen(FakeListener(ignoresStop: true), timeout: .milliseconds(30))
        model.stop()
        await wait { model.phase == .idle }
    }
}
