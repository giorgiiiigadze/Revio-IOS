import Foundation
import Observation

enum SessionLaunch: Equatable {
    case practice(PracticeTarget), recall(RecallScope), resume(UUID)
}

@MainActor @Observable
final class PracticeSessionModel {
    let service: ExerciseService
    let launch: SessionLaunch
    private let preferredExercise: (id: UUID, sessionSize: Int)?
    private var api: PracticeService { PracticeService(auth: service.auth) }
    private(set) var session: PracticeSession?
    private(set) var index = 0
    private(set) var result: SessionResult?
    var answer = ""
    var listAnswer: [String] = []
    private(set) var isLoading = false {
        didSet { if isLoading { requestCount += 1 } }
    }
    private(set) var isSkipping = false
    /// Waiting for a single exercise to be saved before leaving it.
    private(set) var isClosing = false
    @ObservationIgnored private var finalizing: Task<Void, any Error>?
    private(set) var error: String?
    private(set) var needsRecovery = false
    private(set) var feedback: ExerciseAttempt?
    private var submission: UUID?
    private var submittedPayload: [String: ExerciseAnswerValue]?
    private let recallRequest = UUID()
    private var revision = 0
    /// Tells a quiet refresh that another request ran while it was waiting.
    @ObservationIgnored private var requestCount = 0
    @ObservationIgnored private var logoutObserver: NSObjectProtocol?
    init(service: ExerciseService, target: PracticeTarget) {
        self.service = service; launch = .practice(target)
        preferredExercise = nil
        observeLogout()
    }
    init(auth: AuthService, launch: SessionLaunch, preferredExercise: (id: UUID, sessionSize: Int)? = nil) {
        service = ExerciseService(auth: auth); self.launch = launch
        self.preferredExercise = preferredExercise
        observeLogout()
    }
    #if DEBUG
    convenience init(previewSession: PracticeSession) {
        let auth = AuthService(baseURL: URL(string: "https://preview.invalid")!)
        self.init(auth: auth, launch: .resume(previewSession.id))
        apply(previewSession, preserveCurrent: false)
    }
    #endif

    private func observeLogout() {
        logoutObserver = NotificationCenter.default.addObserver(forName: .revioSessionCleared, object: nil, queue: nil) { [weak self] notification in
            MainActor.assumeIsolated {
                guard let self, let auth = notification.object as? AuthService, auth === self.service.auth else { return }
                self.clear()
            }
        }
    }
    deinit { if let logoutObserver { NotificationCenter.default.removeObserver(logoutObserver) } }
    var exercises: [Exercise] { session?.exercises.map(\.exercise) ?? [] }
    var row: PracticeSessionExercise? { session?.exercises.indices.contains(index) == true ? session?.exercises[index] : nil }
    var current: Exercise? { row?.exercise }
    var isCompleted: Bool { result?.status == "completed" }
    var isAbandoned: Bool { session?.status == "abandoned" || result?.status == "abandoned" }
    var progress: Double { session?.progress ?? 0 }
    var xpEarned: Int {
        if let xp = result?.xp { return xp.earned }
        let correct = session?.exercises.count(where: Self.earnsXP) ?? 0
        return XP.earned(correctAnswers: correct, sessionType: session?.session_type) + (bonusEarned ? BonusXP.amount : 0)
    }
    /// Correct answers in a row, up to the last answer.
    var combo: Int { Combo.count(in: session?.exercises ?? []) }
    /// Flashcards are self-graded, so they earn no XP.
    var xpAvailable: Int {
        XP.earned(correctAnswers: exercises.count { $0.exercise_type != "flashcard" }, sessionType: session?.session_type)
            + (bonusExerciseID == nil ? 0 : BonusXP.amount)
    }
    /// Started from one exercise's card, so there is nothing to continue to.
    var isSingleExercise: Bool { session?.scope_type == "exercise" }
    var isBonus: Bool { current != nil && current?.id == bonusExerciseID }
    private var bonusExerciseID: UUID? { session?.bonusExerciseID }
    /// Everything the current bonus answer earned, so it matches how far the XP count moves. Nil if it earned nothing.
    var bonusAnswerXP: Int? {
        guard isBonus, bonusEarned else { return nil }
        return XP.earned(correctAnswers: 1, sessionType: session?.session_type) + BonusXP.amount
    }
    private var bonusEarned: Bool {
        session?.exercises.first { $0.id == bonusExerciseID }.map(Self.earnsXP) ?? false
    }
    private static func earnsXP(_ row: PracticeSessionExercise) -> Bool {
        guard let attempt = row.attempt, attempt.completed else { return false }
        return attempt.is_correct == true && attempt.evaluation_method != "self_assessment"
    }
    var pending: Bool { row?.attempt.map { ["pending", "processing"].contains($0.evaluation_status) } ?? false }
    var failed: Bool { row?.attempt?.evaluation_status == "failed" }
    var inputLocked: Bool { isLoading || feedback != nil || needsRecovery || row?.attempt != nil || submittedPayload != nil }
    var canRetrySubmission: Bool { !isLoading && !needsRecovery && submittedPayload != nil && row?.attempt == nil && feedback == nil }
    /// From tapping Check until the result arrives.
    var isChecking: Bool { pending || (isLoading && submittedPayload != nil && feedback == nil) }
    var canContinue: Bool { !inputLocked && hasAnswer }
    /// Stays true while the answer is sent, so its button does not flash as disabled.
    var hasAnswer: Bool {
        guard let current else { return false }
        switch current.content {
        case .multipleChoice(let options): return options.contains { $0.id == answer }
        case .fillInBlank, .activeRecall: return !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: return current.content.listPayload(listAnswer) != nil
        }
    }
    var readyToComplete: Bool { session?.status == "in_progress" && session?.remainingExercises == 0 && feedback == nil }

    func load() async {
        guard !isLoading, service.auth.hasSession else { return }
        if session != nil { await recover(); return }
        isLoading = true; error = nil
        let version = revision
        defer { if version == revision { isLoading = false } }
        do {
            let fetched: PracticeSession
            switch launch {
            case .resume(let id): fetched = try await api.session(id)
            case .recall(let scope):
                let key = scope.key
                guard service.auth.practiceCreationKeys.insert(key).inserted else {
                    throw APIError(status: 409, message: "A recall session is being opened. Please try again shortly.")
                }
                defer { service.auth.practiceCreationKeys.remove(key) }
                let history = try await api.history()
                var saved: PracticeSession?
                for existing in history where existing.session_type == "recall"
                    && existing.scope_type == scope.scope && existing.scope_id == scope.id {
                    let session = try await api.session(existing.id)
                    // A saved review of the same concept may ask another exercise.
                    if let exerciseID = scope.exerciseID, !session.exercises.contains(where: { $0.id == exerciseID }) { continue }
                    saved = session
                    break
                }
                if let saved {
                    fetched = saved
                    service.auth.pendingRecallRequests.removeValue(forKey: key)
                } else {
                    let request = service.auth.pendingRecallRequests[key] ?? recallRequest
                    service.auth.pendingRecallRequests[key] = request
                    do {
                        fetched = try await RecallService(auth: service.auth).create(scope, request: request)
                        service.auth.pendingRecallRequests.removeValue(forKey: key)
                    } catch {
                        if let api = error as? APIError, (400..<500).contains(api.status) { service.auth.pendingRecallRequests.removeValue(forKey: key) }
                        throw error
                    }
                }
            case .practice(let target):
                let key = "\(target.scope):\(target.id)"
                guard service.auth.practiceCreationKeys.insert(key).inserted else {
                    throw APIError(status: 409, message: "A session is being opened. Please try again shortly.")
                }
                defer { service.auth.practiceCreationKeys.remove(key) }
                let history = try await api.history()
                var saved: PracticeSession?
                if let existing = history.first(where: { $0.session_type == "practice" && $0.scope_type == target.scope && $0.scope_id == target.id }) {
                    saved = try await api.session(existing.id)
                    service.auth.uncertainPracticeScopes.removeValue(forKey: key)
                }
                // An exercise answered earlier but never finished is finished now, and then starts over.
                if case .exercise = target, let answered = saved, answered.remainingExercises == 0 {
                    _ = try await api.finalize(answered.id)
                    saved = nil
                }
                if let saved {
                    fetched = saved
                } else {
                    // Practice creation has no backend idempotency key, so an uncertain POST is not repeated right away.
                    // If the history still shows no session after this long, the request never created one.
                    if let sent = service.auth.uncertainPracticeScopes[key],
                       abs(sent.timeIntervalSinceNow) < Self.uncertainRequestLifetime {
                        throw APIError(status: 0, message: "Revio is still checking whether your last session started. Please try again in a minute.")
                    }
                    service.auth.uncertainPracticeScopes[key] = .now
                    do {
                        fetched = try await api.create(target, size: preferredExercise?.sessionSize)
                        service.auth.uncertainPracticeScopes.removeValue(forKey: key)
                    } catch {
                        if Self.createdNothing(error) { service.auth.uncertainPracticeScopes.removeValue(forKey: key) }
                        throw error
                    }
                }
            }
            guard version == revision, service.auth.hasSession, !Task.isCancelled else { return }
            // Exercises added after a session began are not part of it. Continue that session instead of failing.
            let start = fetched.exercises.first { $0.id == preferredExercise?.id && !$0.resolved }?.id
            apply(fetched, preserveCurrent: false, startingAt: start)
        } catch { report(error, version: version) }
    }
    /// Long enough for the server to finish or drop a request whose response never arrived.
    private static let uncertainRequestLifetime: TimeInterval = 60
    /// Rejected or never delivered, so trying again cannot create a second session.
    private static func createdNothing(_ error: Error) -> Bool {
        if let api = error as? APIError { return (400..<500).contains(api.status) }
        let undelivered: [URLError.Code] = [.notConnectedToInternet, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed]
        return (error as? URLError).map { undelivered.contains($0.code) } ?? false
    }
    private func apply(_ fetched: PracticeSession, preserveCurrent: Bool, startingAt: UUID? = nil) {
        let oldExercise = current?.id
        let previous = preserveCurrent ? oldExercise : startingAt
        session = fetched; result = fetched.results
        if let previous, let position = fetched.exercises.firstIndex(where: { $0.id == previous && $0.skipped_at == nil }) {
            index = position
        } else { index = fetched.exercises.firstIndex { !$0.resolved } ?? fetched.exercises.count }
        if !preserveCurrent || current?.id != oldExercise { resetInput() }
        if let attempt = row?.attempt {
            submission = attempt.submission_id; submittedPayload = attempt.submitted_answer
            answer = attempt.submitted_answer["text"]?.text ?? attempt.submitted_answer["option_id"]?.text ?? ""
            if let list = attempt.submitted_answer.values.compactMap(\.list).first { listAnswer = list }
            feedback = attempt.completed ? attempt : nil
        } else { feedback = nil }
        needsRecovery = false
        if let status = row?.attempt?.evaluation_status, !["pending", "processing", "failed", "completed"].contains(status) {
            needsRecovery = true
            error = "This evaluation status is not supported. Refresh the saved session or check backend compatibility."
        }
    }
    func recover() async {
        guard !isLoading, let session, service.auth.hasSession else { return }
        isLoading = true; error = nil
        let version = revision
        defer { if version == revision { isLoading = false } }
        do {
            let fetched = try await api.session(session.id)
            guard version == revision, service.auth.hasSession else { return }
            apply(fetched, preserveCurrent: true)
        } catch { report(error, version: version) }
    }
    /// Catches up after the app was away, without locking the exercise while a slow server answers.
    func refreshQuietly() async {
        guard !isLoading, finalizing == nil, !isCompleted, !isAbandoned, let session, service.auth.hasSession else { return }
        let version = revision, requests = requestCount
        guard let fetched = try? await api.session(session.id),
              version == revision, requests == requestCount, finalizing == nil, service.auth.hasSession else { return }
        error = nil
        apply(fetched, preserveCurrent: true)
    }
    func submit(rating: FlashcardRating? = nil, retryFailed: Bool = false) async {
        guard !isLoading, !needsRecovery, feedback == nil, let session, session.status == "in_progress", let current else { return }
        if pending && !retryFailed { return }
        if failed && !retryFailed { return }
        guard submittedPayload != nil || canContinue || (rating != nil && row?.revealed_at != nil) else { return }
        let payload = submittedPayload
            ?? rating.map { ["rating": .text($0.rawValue)] }
            ?? current.content.listPayload(listAnswer)
            ?? [current.exercise_type == "multiple_choice" ? "option_id" : "text": .text(answer)]
        submission = submission ?? UUID(); submittedPayload = payload
        let id = submission!, version = revision
        isLoading = true; error = nil
        defer { if version == revision { isLoading = false } }
        do {
            let attempt = try await api.answer(session.id, exercise: current.id, submission: id, payload: payload, retry: retryFailed)
            // The reply holds the whole result, so the feedback does not wait for a second request.
            let fetched: PracticeSession
            if let updated = session.recording(attempt) { fetched = updated } else { fetched = try await api.session(session.id) }
            guard version == revision, service.auth.hasSession else { return }
            apply(fetched, preserveCurrent: true)
        } catch {
            guard version == revision, service.auth.hasSession else { return }
            // A response can be lost after the answer was saved. Reconcile before allowing any retry.
            needsRecovery = true
            do {
                let fetched = try await api.session(session.id)
                guard version == revision, service.auth.hasSession else { return }
                apply(fetched, preserveCurrent: true)
                if row?.attempt == nil, let validation = error as? APIError, [400, 422].contains(validation.status) {
                    // A verified rejection created no attempt. Keep the draft editable so validation can be corrected.
                    submission = nil; submittedPayload = nil
                }
                if feedback == nil && !failed && !pending { report(error, version: version) }
            } catch { report(error, version: version) }
        }
    }
    func reveal() async { await action("reveal") }
    func skip() async {
        // An answer whose evaluation failed can be skipped; any other submitted answer cannot.
        guard !needsRecovery, failed || (row?.attempt == nil && submittedPayload == nil) else { return }
        isSkipping = true
        defer { isSkipping = false }
        await action("skip")
    }
    private func action(_ name: String) async {
        guard !isLoading, let session, session.status == "in_progress", let current else { return }
        isLoading = true; error = nil
        let version = revision
        defer { if version == revision { isLoading = false } }
        do {
            try await api.action(session.id, name, exercise: current.id)
            let fetched: PracticeSession
            if name == "skip", let updated = session.skipping(current.id) {
                fetched = updated
            } else {
                fetched = try await api.session(session.id)
            }
            guard version == revision, service.auth.hasSession else { return }
            apply(fetched, preserveCurrent: name == "reveal")
        } catch {
            guard version == revision, service.auth.hasSession else { return }
            needsRecovery = true; report(error, version: version)
        }
    }
    func continueAfterFeedback() {
        guard !isLoading, feedback?.completed == true else { return }
        index = session?.exercises.firstIndex { !$0.resolved } ?? exercises.count
        resetInput()
    }
    private func resetInput() {
        answer = ""
        listAnswer = current?.content.initialList ?? []
        submission = nil
        submittedPayload = nil
        feedback = nil
        error = nil
    }
    func finish(abandon: Bool = false) async {
        guard !isLoading, let session, abandon || readyToComplete else { return }
        isLoading = true; error = nil
        let version = revision
        defer { if version == revision { isLoading = false } }
        do {
            let result = try await api.finalize(session.id, abandon: abandon)
            guard version == revision, service.auth.hasSession else { return }
            self.result = result
            NotificationCenter.default.post(name: .revioLearningChanged, object: service.auth)
        } catch { report(error, version: version) }
    }
    /// Starts saving a single exercise while its feedback is being read, so Continue rarely has to wait.
    func startSavingSingleExercise() {
        guard finalizing == nil, isSingleExercise, let session, session.remainingExercises == 0 else { return }
        finalizing = Task { [api] in _ = try await api.finalize(session.id) }
    }
    /// Saves the only exercise and its XP while its feedback stays on screen. True once it can close.
    func finishSingleExercise() async -> Bool {
        guard !isClosing else { return false }
        startSavingSingleExercise()
        guard let finalizing else { return false }
        isClosing = true; error = nil
        let version = revision
        defer { if version == revision { isClosing = false } }
        do {
            do {
                try await finalizing.value
            } catch {
                guard version == revision, service.auth.hasSession else { return false }
                // The early try failed while the feedback was being read, so try once more now.
                self.finalizing = nil
                startSavingSingleExercise()
                try await self.finalizing?.value
            }
            guard version == revision, service.auth.hasSession else { return false }
            NotificationCenter.default.post(name: .revioLearningChanged, object: service.auth)
            return true
        } catch {
            if version == revision { self.finalizing = nil }
            report(error, version: version)
            return false
        }
    }
    private func report(_ error: Error, version: Int) {
        guard revision == version, service.auth.hasSession, !Task.isCancelled else { return }
        self.error = learningError(error)
    }
    func clear() {
        revision += 1; session = nil; result = nil; index = 0; resetInput()
        needsRecovery = false; isLoading = false; isClosing = false; finalizing = nil
    }
}
