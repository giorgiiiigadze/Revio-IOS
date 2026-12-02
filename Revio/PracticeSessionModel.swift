import Foundation
import Observation

@MainActor @Observable
final class PracticeSessionModel {
    let service: ExerciseService
    let target: PracticeTarget
    private(set) var exercises: [Exercise] = []
    private(set) var index = 0
    private(set) var responses: [UUID: String] = [:]
    private(set) var skipped = Set<UUID>()
    var answer = ""
    private(set) var isLoading = false
    private(set) var isCompleted = false
    private(set) var error: String?
    private var revision = 0
    @ObservationIgnored private var logoutObserver: NSObjectProtocol?
    init(service: ExerciseService, target: PracticeTarget) {
        self.service = service; self.target = target
        logoutObserver = NotificationCenter.default.addObserver(forName: .revioSessionCleared, object: nil, queue: nil) { [weak self] notification in
            MainActor.assumeIsolated {
                guard let self, let auth = notification.object as? AuthService, auth === self.service.auth else { return }
                self.clear()
            }
        }
    }
    deinit { if let logoutObserver { NotificationCenter.default.removeObserver(logoutObserver) } }
    var current: Exercise? { exercises.indices.contains(index) ? exercises[index] : nil }
    var progress: Double { exercises.isEmpty ? 0 : Double(index) / Double(exercises.count) }
    var canContinue: Bool {
        guard let current else { return false }
        switch current.content {
        case .multipleChoice(let options): return options.contains { $0.id == answer }
        case .fillInBlank, .activeRecall: return !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: return false
        }
    }
    func load() async {
        guard !isLoading, service.auth.hasSession else { return }
        clear(); isLoading = true
        let version = revision
        defer { if revision == version { isLoading = false } }
        do {
            let fetched = try await service.exercises(target)
            try Task.checkCancellation()
            guard revision == version, service.auth.hasSession else { return }
            exercises = fetched
        } catch {
            guard revision == version, service.auth.hasSession, !Task.isCancelled else { return }
            self.error = learningError(error)
        }
    }
    func advance(skip: Bool = false) {
        guard let current, skip || canContinue else { return }
        if skip { skipped.insert(current.id) } else { responses[current.id] = answer }
        answer = ""; index += 1
        isCompleted = index == exercises.count
    }
    func clear() {
        revision += 1
        exercises = []; responses = [:]; skipped = []; index = 0; answer = ""
        error = nil; isCompleted = false; isLoading = false
    }
}
