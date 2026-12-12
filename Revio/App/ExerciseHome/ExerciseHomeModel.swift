import Foundation
import Observation

@MainActor
@Observable
final class ExerciseHomeModel {
    let auth: AuthService?
    private(set) var exercises: [HomeExercise] = []
    private(set) var sessionProgress: [UUID: CoverSessionProgress] = [:]
    private(set) var loaded = false
    private(set) var error: String?
    private var loading = false
    private var loadingSessionProgress = false

    init(auth: AuthService) {
        self.auth = auth
    }

    #if DEBUG
    init(samples: [HomeExercise]) {
        auth = nil
        exercises = samples
        loaded = true
    }
    #endif

    func refreshAll() async {
        async let catalog: Void = refresh()
        async let progress: Void = refreshSessionProgress()
        _ = await (catalog, progress)
    }

    func refreshSessionProgress() async {
        guard let auth, auth.hasSession, !loadingSessionProgress else { return }
        loadingSessionProgress = true
        defer { loadingSessionProgress = false }

        do {
            let api = PracticeService(auth: auth)
            let history = try await api.history()
            var progressByExercise: [UUID: CoverSessionProgress] = [:]
            for entry in history {
                try Task.checkCancellation()
                let session = try await api.session(entry.id)
                guard session.status == "in_progress", session.hasStarted,
                      let exerciseID = session.lastInteractedExerciseID else { continue }
                let progress = CoverSessionProgress(session: session)
                let existing = progressByExercise[exerciseID]
                if existing == nil || (progress.homeResumeDeadline ?? .distantPast) > (existing?.homeResumeDeadline ?? .distantPast) {
                    progressByExercise[exerciseID] = progress
                }
            }
            try Task.checkCancellation()
            guard auth.hasSession else { return }
            sessionProgress = progressByExercise
        } catch {
            // Keep the last successfully fetched progress if a refresh fails.
        }
    }

    func refresh() async {
        guard let auth, !loading, auth.hasSession else { return }
        loading = true
        defer { loading = false }
        do {
            let sources: [SourceMaterial] = try await PracticeService(auth: auth).pages("sources/")
            let dueConcepts = Set(try await RecallService(auth: auth).due().map(\.concept_id))
            let service = ExerciseService(auth: auth)
            var catalog: [HomeExercise] = []
            var seen = Set<UUID>()
            for source in sources {
                try Task.checkCancellation()
                for exercise in try await service.exercises(.source(source.id)) {
                    switch exercise.content {
                    case .invalid, .unsupported: continue
                    default: break
                    }
                    if seen.insert(exercise.id).inserted {
                        catalog.append(HomeExercise(exercise: exercise, sourceTitle: source.title.isEmpty ? "Practice" : source.title, isAvailableNow: dueConcepts.contains(exercise.concept_id)))
                    }
                }
            }
            try Task.checkCancellation()
            guard auth.hasSession else { return }
            // Alternate badges while preserving each badge's exercise order.
            var badgePositions: [String: Int] = [:]
            let ranked = catalog.enumerated().map { index, item in
                let badge = item.sourceTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let position = badgePositions[badge, default: 0]
                badgePositions[badge] = position + 1
                return (item: item, position: position, originalIndex: index)
            }
            exercises = ranked.sorted {
                if $0.position == $1.position { return $0.originalIndex < $1.originalIndex }
                return $0.position < $1.position
            }.map(\.item)
            loaded = true
            error = nil
        } catch {
            guard !Task.isCancelled, auth.hasSession else { return }
            self.error = learningError(error)
        }
    }
}
