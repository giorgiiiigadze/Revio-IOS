import Foundation
import Observation
#if DEBUG && os(iOS)
import SwiftUI
#endif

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
    private(set) var isLoading = false
    private(set) var error: String?
    private(set) var needsRecovery = false
    private(set) var feedback: ExerciseAttempt?
    private var submission: UUID?
    private var submittedPayload: [String: ExerciseAnswerValue]?
    private let recallRequest = UUID()
    private var revision = 0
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
    var pending: Bool { row?.attempt.map { ["pending", "processing"].contains($0.evaluation_status) } ?? false }
    var failed: Bool { row?.attempt?.evaluation_status == "failed" }
    var inputLocked: Bool { isLoading || feedback != nil || needsRecovery || row?.attempt != nil || submittedPayload != nil }
    var canRetrySubmission: Bool { !isLoading && !needsRecovery && submittedPayload != nil && row?.attempt == nil && feedback == nil }
    var canContinue: Bool {
        guard let current, !inputLocked else { return false }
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
                if let existing = history.first(where: { session in
                    session.session_type == "recall" && session.scope_type == scope.scope && session.scope_id == scope.id
                }) {
                    fetched = try await api.session(existing.id)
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
                if let existing = history.first(where: { $0.session_type == "practice" && $0.scope_type == target.scope && $0.scope_id == target.id }) {
                    fetched = try await api.session(existing.id)
                    service.auth.uncertainPracticeScopes.remove(key)
                } else {
                    guard !service.auth.uncertainPracticeScopes.contains(key) else {
                        throw APIError(status: 0, message: "The previous session request is still uncertain. Check saved sessions again before starting another.")
                    }
                    // Practice creation has no backend idempotency key. Never automatically repeat an uncertain POST.
                    service.auth.uncertainPracticeScopes.insert(key)
                    do {
                        fetched = try await api.create(target, size: preferredExercise?.sessionSize)
                        service.auth.uncertainPracticeScopes.remove(key)
                    } catch {
                        if Self.createdNothing(error) { service.auth.uncertainPracticeScopes.remove(key) }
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
            _ = try await api.answer(session.id, exercise: current.id, submission: id, payload: payload, retry: retryFailed)
            let fetched = try await api.session(session.id)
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
        await action("skip")
    }
    private func action(_ name: String) async {
        guard !isLoading, let session, session.status == "in_progress", let current else { return }
        isLoading = true; error = nil
        let version = revision
        defer { if version == revision { isLoading = false } }
        do {
            try await api.action(session.id, name, exercise: current.id)
            let fetched = try await api.session(session.id)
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
    private func report(_ error: Error, version: Int) {
        guard revision == version, service.auth.hasSession, !Task.isCancelled else { return }
        self.error = learningError(error)
    }
    func clear() {
        revision += 1; session = nil; result = nil; index = 0; resetInput()
        needsRecovery = false; isLoading = false
    }
}

#if DEBUG
@MainActor
final class PracticeSessionPreview {
    let conceptID = UUID()

    private struct Sample {
        let type: String
        let question: String
        var content: [String: Any] = [:]
        let reference: [String: String]
        let explanation: String
    }

    private let samples = [
        Sample(
            type: "multiple_choice",
            question: "Which gas do plants take in for photosynthesis?",
            content: ["options": [
                ["id": "a", "text": "Oxygen"],
                ["id": "b", "text": "Carbon dioxide"],
                ["id": "c", "text": "Nitrogen"],
                ["id": "d", "text": "Hydrogen"]
            ]],
            reference: ["option_id": "b", "text": "Carbon dioxide"],
            explanation: "Plants use carbon dioxide to make sugars during photosynthesis."
        ),
        Sample(
            type: "fill_in_blank",
            question: "Fill in the missing word.",
            content: ["sentence": "The green pigment that captures light is {{blank}}."],
            reference: ["text": "chlorophyll"],
            explanation: "Chlorophyll absorbs light energy, which the plant uses for photosynthesis."
        ),
        Sample(
            type: "active_recall",
            question: "What are the two main products of photosynthesis?",
            reference: ["text": "Glucose and oxygen"],
            explanation: "Photosynthesis produces glucose and releases oxygen."
        ),
        Sample(
            type: "flashcard",
            question: "What are stomata?",
            reference: ["text": "Tiny pores on leaves that regulate gas exchange."],
            explanation: "Stomata let carbon dioxide enter while oxygen and water vapor can leave."
        )
    ]
    private var sessionID = UUID()
    private var status = "in_progress"
    private var rows: [[String: Any]] = []
    private var attempts: [[String: Any]] { rows.compactMap { $0["attempt"] as? [String: Any] } }
    private var skippedCount: Int { rows.count { $0["skipped_at"] != nil } }
    private var started = Date()
    private var completed: Date?
    private let dates = ISO8601DateFormatter()

    func makeAuth() -> AuthService {
        AuthService(previewResponse: response)
    }

    private var sessionPath: String { "practice/sessions/\(sessionID.uuidString)/" }

    private func response(path: String, method: String, body: [String: Any]?) throws -> Data {
        let payload: [String: Any]
        switch (method, path) {
        case ("GET", "practice/sessions/?status=in_progress"):
            let history = rows.isEmpty || status != "in_progress" ? [] : [sessionHeader]
            payload = ["count": history.count, "next": NSNull(), "results": history]
        case ("POST", "practice/sessions/"):
            start()
            payload = session
        case ("GET", sessionPath):
            payload = session
        case ("POST", sessionPath + "answer/"):
            let position = try exercisePosition(body)
            guard let answer = body?["answer"] as? [String: String],
                  let submissionID = body?["submission_id"] as? String else { throw URLError(.badServerResponse) }
            payload = evaluate(answer, submissionID: submissionID, position: position)
            rows[position]["attempt"] = payload
        case ("POST", sessionPath + "reveal/"):
            let position = try exercisePosition(body)
            rows[position]["revealed_at"] = dates.string(from: .now)
            rows[position]["correct_answer"] = samples[position].reference
            rows[position]["explanation"] = samples[position].explanation
            payload = [:]
        case ("POST", sessionPath + "skip/"):
            rows[try exercisePosition(body)]["skipped_at"] = dates.string(from: .now)
            payload = [:]
        case ("POST", sessionPath + "complete/"), ("POST", sessionPath + "abandon/"):
            status = path.hasSuffix("abandon/") ? "abandoned" : "completed"
            completed = .now
            payload = result
        default:
            throw URLError(.unsupportedURL)
        }
        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func start() {
        sessionID = UUID()
        status = "in_progress"
        started = .now
        completed = nil
        rows = samples.enumerated().map { position, sample in
            ["id": UUID().uuidString, "concept_id": conceptID.uuidString, "position": position,
             "exercise_type": sample.type, "question": sample.question, "difficulty": "easy", "content": sample.content]
        }
    }

    private func exercisePosition(_ body: [String: Any]?) throws -> Int {
        guard let id = body?["exercise_id"] as? String,
              let position = rows.firstIndex(where: { $0["id"] as? String == id }) else {
            throw URLError(.badServerResponse)
        }
        return position
    }

    private func evaluate(_ answer: [String: String], submissionID: String, position: Int) -> [String: Any] {
        let sample = samples[position]
        var attempt: [String: Any] = [
            "attempt_id": UUID().uuidString, "submission_id": submissionID, "exercise_id": rows[position]["id"]!,
            "submitted_answer": answer, "evaluation_status": "completed", "correct_answer": sample.reference,
            "explanation": sample.explanation, "created_at": dates.string(from: .now)
        ]
        if answer["rating"] != nil {
            attempt["evaluation_method"] = "self_assessment"
            attempt["feedback"] = "Self-assessment saved."
        } else {
            let text = (answer["text"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let correct: Bool
            switch sample.type {
            case "multiple_choice": correct = answer["option_id"] == sample.reference["option_id"]
            case "active_recall": correct = text.contains("glucose") && text.contains("oxygen")
            default: correct = text == sample.reference["text"]
            }
            attempt["evaluation_method"] = sample.type == "active_recall" ? "ai" : "exact_match"
            attempt["is_correct"] = correct
            attempt["score"] = correct ? 1 : 0
            attempt["assessment"] = correct ? "correct" : "incorrect"
            attempt["feedback"] = sample.explanation
        }
        return attempt
    }

    private var sessionHeader: [String: Any] {
        ["id": sessionID.uuidString, "scope_id": conceptID.uuidString, "scope_type": "concept",
         "session_type": "practice", "status": status, "started_at": dates.string(from: started)]
    }

    private var session: [String: Any] {
        var payload = sessionHeader
        payload["total_exercises"] = rows.count
        payload["answered_exercises"] = attempts.count
        payload["skipped_exercises"] = skippedCount
        payload["exercises"] = rows
        if completed != nil { payload["results"] = result }
        return payload
    }

    private var result: [String: Any] {
        let attempts = self.attempts
        let correct = attempts.count { $0["is_correct"] as? Bool == true }
        let incorrect = attempts.count { $0["is_correct"] as? Bool == false }
        let objectiveCount = correct + incorrect
        var ratings: [String: Int] = [:]
        for attempt in attempts {
            if let rating = (attempt["submitted_answer"] as? [String: String])?["rating"] {
                ratings[rating, default: 0] += 1
            }
        }
        let end = completed ?? .now
        var payload: [String: Any] = [
            "session_id": sessionID.uuidString, "status": status, "total_exercises": rows.count,
            "answered_exercises": attempts.count, "skipped_exercises": skippedCount,
            "objective_answer_count": objectiveCount, "correct_answers": correct, "incorrect_answers": incorrect,
            "partially_correct_answers": 0, "flashcard_ratings": ratings,
            "completed_at": dates.string(from: end), "duration_seconds": end.timeIntervalSince(started),
            "recall_updates": []
        ]
        if objectiveCount > 0 {
            let average = Double(correct) / Double(objectiveCount)
            payload["objective_accuracy_percentage"] = average * 100
            payload["average_objective_score"] = average
        }
        return payload
    }
}
#endif

#if DEBUG && os(iOS)
private struct PracticeSessionFlowPreview: View {
    @State private var sample = PracticeSessionPreview()

    var body: some View {
        NavigationStack {
            NavigationLink("Start practice") {
                PracticeSessionPreviewRun(sample: $sample)
            }
            .modifier(ExercisePrimaryActionStyle())
            .padding()
            .frame(maxHeight: .infinity)
            .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
        }
    }
}

private struct PracticeSessionPreviewRun: View {
    @Binding var sample: PracticeSessionPreview

    var body: some View {
        PracticeSessionView(auth: sample.makeAuth(), target: .concept(sample.conceptID)) {
            sample = PracticeSessionPreview()
        }
        .id(sample.conceptID)
    }
}

#Preview("Practice Session Flow — Dark") {
    PracticeSessionFlowPreview()
        .preferredColorScheme(.dark)
}

#Preview("Practice Session Flow — Light") {
    PracticeSessionFlowPreview()
        .preferredColorScheme(.light)
}
#endif
