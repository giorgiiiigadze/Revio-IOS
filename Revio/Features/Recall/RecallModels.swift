import Foundation
import Observation

@MainActor @Observable
final class RecallDashboardModel {
    let service: RecallService
    private(set) var summary: RecallSummary?
    private(set) var due: [RecallState] = []
    private(set) var upcoming: [RecallState] = []
    private(set) var sessions: [SessionHistory] = []
    private(set) var busy = false
    private(set) var error: String?
    private var revision = 0
    @ObservationIgnored private var observer: NSObjectProtocol?
    init(auth: AuthService) {
        service = RecallService(auth: auth)
        observer = NotificationCenter.default.addObserver(forName: .revioSessionCleared, object: nil, queue: nil) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, let auth = note.object as? AuthService, auth === self.service.auth else { return }
                self.revision += 1; self.summary = nil; self.due = []; self.upcoming = []; self.sessions = []; self.error = nil; self.busy = false
            }
        }
    }
    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
    func refresh() async {
        guard service.auth.hasSession else { return }
        revision += 1; let version = revision
        busy = true; error = nil
        defer { if version == revision { busy = false } }
        do {
            async let summary = service.summary()
            async let due = service.due()
            async let upcoming = service.upcoming()
            async let sessions = PracticeService(auth: service.auth).history()
            let values = try await (summary, due, upcoming, sessions)
            try Task.checkCancellation()
            guard version == revision, service.auth.hasSession else { return }
            self.summary = values.0; self.due = values.1
            let dueIDs = Set(values.1.map(\.id))
            self.upcoming = values.2.filter { !dueIDs.contains($0.id) }; self.sessions = values.3
        } catch {
            guard version == revision, !Task.isCancelled, service.auth.hasSession else { return }
            self.error = learningError(error)
        }
    }
}
struct CompletedRecall: Identifiable {
    let sessionID: UUID
    let concept: RecallUpdate
    let completedAt: Date
    var id: String { "\(sessionID):\(concept.id)" }
}
struct CompletedSession: Decodable { let id: UUID; let results: SessionResult }
@MainActor @Observable
final class RecallScheduleModel {
    let service: RecallService
    var date = Date()
    var subject: UUID?
    private(set) var subjects: [Subject] = []
    private(set) var days: [RecallCalendarDay] = []
    private(set) var scheduled: [RecallState] = []
    private(set) var completed: [CompletedRecall] = []
    private(set) var busy = false
    private(set) var error: String?
    private var revision = 0
    @ObservationIgnored private var observer: NSObjectProtocol?
    init(auth: AuthService) {
        service = RecallService(auth: auth)
        observer = NotificationCenter.default.addObserver(forName: .revioSessionCleared, object: nil, queue: nil) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, let auth = note.object as? AuthService, auth === self.service.auth else { return }
                self.revision += 1; self.days = []; self.scheduled = []; self.completed = []; self.subjects = []; self.subject = nil; self.error = nil; self.busy = false
            }
        }
    }
    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
    var requestKey: String { "\(RecallService.day(date)):\(subject?.uuidString ?? "all"):\(TimeZone.current.identifier)" }
    func refresh() async {
        guard service.auth.hasSession else { return }
        revision += 1; let version = revision
        let selectedDate = date, selectedSubject = subject
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = .current
        guard let interval = calendar.dateInterval(of: .month, for: selectedDate),
              let last = calendar.date(byAdding: .day, value: -1, to: interval.end) else { return }
        busy = true; error = nil
        // Hide rows belonging to the previous selected date while refreshing.
        scheduled = []; completed = []; days = []
        defer { if version == revision { busy = false } }
        do {
            async let counts = service.schedule(start: interval.start, end: last, subject: selectedSubject)
            async let due = service.due(subject: selectedSubject)
            async let upcoming = service.upcoming(subject: selectedSubject)
            async let subjects = service.subjects()
            async let history = service.completedSessions()
            let values = try await (counts, due, upcoming, subjects, history)
            try Task.checkCancellation()
            guard version == revision, service.auth.hasSession else { return }
            self.days = values.0.days
            var seen = Set<UUID>()
            let rows = (values.1 + values.2).filter { seen.insert($0.id).inserted && calendar.isDate($0.next_review_at, inSameDayAs: selectedDate) }
            scheduled = rows.sorted { $0.next_review_at < $1.next_review_at }
            self.subjects = values.3
            // Completed session results retain actual review snapshots, even after future dates change.
            // Subject ownership is resolved from current recall states; no speculative history is generated.
            let eligibleConcepts = Set((values.1 + values.2).map(\.concept_id))
            completed = values.4.flatMap { session -> [CompletedRecall] in
                guard calendar.isDate(session.results.completed_at, inSameDayAs: selectedDate) else { return [] }
                return (session.results.recall_updates ?? []).filter { selectedSubject == nil || eligibleConcepts.contains($0.concept_id) }
                    .map { CompletedRecall(sessionID: session.id, concept: $0, completedAt: session.results.completed_at) }
            }
        } catch {
            guard version == revision, !Task.isCancelled, service.auth.hasSession else { return }
            self.error = learningError(error)
        }
    }
}
