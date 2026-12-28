import Foundation
import Observation

/// Puts dictated words into an answer the learner may already have started.
nonisolated enum SpokenAnswer {
    /// The longest answer the backend accepts. It counts Unicode scalars.
    static let maxLength = 4000

    /// Adds a space only where the two parts would otherwise run together.
    static func join(_ start: String, _ end: String) -> String {
        guard let last = start.last, let first = end.first else { return start + end }
        return last.isWhitespace || first.isWhitespace || ".,;:!?…".contains(first) ? start + end : start + " " + end
    }

    static func adding(_ spoken: String, to draft: String, maxLength: Int = maxLength) -> String {
        let spoken = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !spoken.isEmpty else { return draft }
        var answer = join(draft, spoken)
        var excess = answer.unicodeScalars.count - maxLength
        while excess > 0, answer.count > draft.count {
            excess -= answer.removeLast().unicodeScalars.count
        }
        return answer
    }

    static func isFull(_ answer: String, maxLength: Int = maxLength) -> Bool {
        answer.unicodeScalars.count >= maxLength
    }

    /// The question's longer words, which the learner is likely to say back.
    static func hints(from question: String) -> [String] {
        var seen = Set<String>()
        return question.split { !$0.isLetter && $0 != "-" }.map(String.init)
            .filter { $0.count >= 5 && seen.insert($0.lowercased()).inserted }
    }
}

nonisolated enum SpeechEvent: Sendable, Equatable {
    /// Everything heard so far. The last words may still change.
    case heard(String)
    /// Loudness from 0 to 1.
    case level(Double)
}

nonisolated enum SpeechProblem: Error, Equatable {
    case microphoneDenied, unsupported, failed, nothingHeard
}

/// Listens once. Every recording uses a new listener.
nonisolated protocol SpeechListening: Sendable {
    /// Returns once the microphone is on. The events end when listening does.
    func start(hints: [String]) async throws -> AsyncThrowingStream<SpeechEvent, any Error>
    /// Turns the microphone off and lets the last words arrive.
    func stop() async
    /// Turns everything off at once. Safe to call more than once.
    func cancel() async
}

@MainActor @Observable
final class SpokenAnswerModel {
    enum Phase { case idle, preparing, listening, finishing }

    private(set) var phase = Phase.idle
    private(set) var problem: SpeechProblem?
    private(set) var level = 0.0

    @ObservationIgnored private let makeListener: @MainActor () -> any SpeechListening
    @ObservationIgnored private let finishTimeout: Duration
    @ObservationIgnored private var listener: (any SpeechListening)?
    @ObservationIgnored private var run: Task<Void, Never>?
    /// Changes with every recording, so late words from an old one are ignored.
    @ObservationIgnored private var runID: UUID?

    init(finishTimeout: Duration = .seconds(3), makeListener: @escaping @MainActor () -> any SpeechListening) {
        self.finishTimeout = finishTimeout
        self.makeListener = makeListener
    }

    func start(draft: String, hints: [String] = [], update: @escaping @MainActor (String) -> Void) {
        guard phase == .idle, !SpokenAnswer.isFull(draft) else { return }
        let id = UUID(), listener = makeListener(), previous = run
        runID = id; self.listener = listener
        phase = .preparing; problem = nil; level = 0
        run = Task { [weak self] in
            // Two recordings must never hold the microphone at once.
            await previous?.value
            var problem: SpeechProblem?
            var heardWords = false
            do {
                try Task.checkCancellation()
                let events = try await listener.start(hints: hints)
                if self?.runID == id { self?.phase = .listening }
                for try await event in events {
                    guard let self, self.runID == id else { break }
                    switch event {
                    case .level(let level): self.level = level
                    case .heard(let words):
                        let answer = SpokenAnswer.adding(words, to: draft)
                        if answer != draft { heardWords = true }
                        update(answer)
                        if SpokenAnswer.isFull(answer) { self.stop() }
                    }
                }
                if !heardWords { problem = .nothingHeard }
            } catch {
                problem = error as? SpeechProblem ?? .failed
            }
            await listener.cancel()
            guard let self, self.runID == id else { return }
            self.reset()
            self.problem = problem
        }
    }

    func stop() {
        guard phase == .listening, let listener, let id = runID else { return cancel() }
        phase = .finishing; level = 0
        Task { await listener.stop() }
        Task { [weak self, finishTimeout] in
            try? await Task.sleep(for: finishTimeout)
            if self?.runID == id { self?.cancel() }
        }
    }

    /// Stops at once. Words already shown stay.
    func cancel() {
        guard phase != .idle, let listener else { return }
        reset()
        run?.cancel()
        Task { await listener.cancel() }
    }

    private func reset() {
        runID = nil; listener = nil
        phase = .idle; level = 0
    }
}
