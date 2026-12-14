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
    private var endedSessionIDs: Set<UUID> = []
    private var checkedFinishedSessionIDs: Set<UUID> = []
    private var completedExerciseIDs: Set<UUID> = []

    init(auth: AuthService) {
        self.auth = auth
    }

    #if DEBUG
    init(samples: [HomeExercise], completedExerciseIDs: Set<UUID> = []) {
        auth = nil
        exercises = samples
        self.completedExerciseIDs = completedExerciseIDs
        loaded = true
    }
    #endif

    var concepts: [HomeConcept] {
        let grouped = Dictionary(grouping: exercises) { $0.exercise.concept_id }
        var seen = Set<UUID>()
        var cards = exercises.compactMap { exercise -> HomeConcept? in
            let id = exercise.exercise.concept_id
            guard seen.insert(id).inserted, let members = grouped[id] else { return nil }
            return HomeConcept(id: id, title: exercise.conceptTitle,
                               subjectTitle: exercise.subjectTitle ?? exercise.sourceTitle, exercises: members,
                               completedExerciseIDs: completedExerciseIDs,
                               palette: .forBadge(exercise.conceptTitle))
        }

        for index in cards.indices.dropFirst() {
            let previousPalette = cards[index - 1].palette
            guard cards[index].palette == previousPalette else { continue }

            let nextPalette = cards.indices.contains(index + 1) ? cards[index + 1].palette : nil
            if let alternate = RevioBadgePalette.allCases.first(where: {
                $0 != previousPalette && $0 != nextPalette
            }) {
                cards[index].palette = alternate
            }
        }

        return cards
    }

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
            let history: [SessionHistory] = try await api.pages("practice/sessions/")
            // Backfill saved history in batches and only fetch each finalized session once.
            let uncheckedFinished = history.filter {
                ($0.status == "completed" || $0.status == "abandoned") && !checkedFinishedSessionIDs.contains($0.id)
            }
            let active = history.filter { $0.status == "in_progress" }
            let entries = active + uncheckedFinished.prefix(20)
            var completed = completedExerciseIDs
            var checkedFinished = checkedFinishedSessionIDs
            var progressByExercise: [UUID: CoverSessionProgress] = [:]
            for entry in entries {
                try Task.checkCancellation()
                let session: PracticeSession
                do {
                    session = try await api.session(entry.id)
                } catch {
                    try Task.checkCancellation()
                    if entry.status == "in_progress" { throw error }
                    continue
                }
                guard auth.hasSession else { return }
                completed.formUnion(session.exercises.lazy.filter { $0.attempt?.completed == true }.map(\.id))
                if session.status == "completed" || session.status == "abandoned" {
                    checkedFinished.insert(session.id)
                }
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
            checkedFinishedSessionIDs = checkedFinished
            completedExerciseIDs = completed
            sessionProgress = progressByExercise.filter { !endedSessionIDs.contains($0.value.sessionID) }
        } catch {
            // Keep the last successfully fetched progress if a refresh fails.
        }
    }

    func endSession(_ id: UUID) async throws {
        guard let auth, auth.hasSession else { return }
        _ = try await PracticeService(auth: auth).finalize(id, abandon: true)
        guard auth.hasSession else { return }
        endedSessionIDs.insert(id)
        sessionProgress = sessionProgress.filter { $0.value.sessionID != id }
        NotificationCenter.default.post(name: .revioLearningChanged, object: auth)
    }

    func refresh() async {
        guard let auth, !loading, auth.hasSession else { return }
        loading = true
        defer { loading = false }
        do {
            let sources: [SourceMaterial] = try await PracticeService(auth: auth).pages("sources/")
            let dueStates = try await RecallService(auth: auth).due()
            let dueByConcept = Dictionary(dueStates.map { ($0.concept_id, $0) }, uniquingKeysWith: { first, _ in first })
            let knowledgeService = KnowledgeService(auth: auth)
            let service = ExerciseService(auth: auth)
            var catalog: [HomeExercise] = []
            var seen = Set<UUID>()
            for source in sources {
                try Task.checkCancellation()
                let sourceExercises = try await service.exercises(.source(source.id)).filter { exercise in
                    switch exercise.content {
                    case .invalid, .unsupported: return false
                    default: return seen.insert(exercise.id).inserted
                    }
                }
                guard !sourceExercises.isEmpty else { continue }
                let knowledge = try await knowledgeService.knowledge(source.id)
                let concepts = Dictionary(knowledge.concepts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                let topics = Dictionary(knowledge.topics.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                let subjects = Dictionary(knowledge.subjects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                for exercise in sourceExercises {
                    let concept = concepts[exercise.concept_id]
                    let due = dueByConcept[exercise.concept_id]
                    let subjectTitle = concept.flatMap { topics[$0.topic] }.flatMap { subjects[$0.subject]?.title }
                    catalog.append(HomeExercise(
                        exercise: exercise,
                        sourceTitle: source.title.isEmpty ? "Practice" : source.title,
                        isAvailableNow: due != nil,
                        conceptTitle: concept?.title ?? due?.concept_title ?? "Practice concept",
                        subjectTitle: subjectTitle ?? due?.subject.title
                    ))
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
