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
            self.upcoming = values.2.filter { !dueIDs.contains($0.id) }
            // A single exercise continues from its own card.
            self.sessions = values.3.filter { $0.scope_type != "exercise" }
        } catch {
            guard version == revision, !Task.isCancelled, service.auth.hasSession else { return }
            self.error = learningError(error)
        }
    }
}
