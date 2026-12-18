import Foundation
import Observation

@MainActor
@Observable
final class ExerciseHomeModel {
    let auth: AuthService?
    private(set) var exercises: [HomeExercise] = []
    private(set) var upcomingReviews: [RecallState] = []
    private(set) var sessionProgress: [UUID: CoverSessionProgress] = [:]
    private(set) var loaded = false
    private(set) var error: PageLoadFailure?
    private(set) var loading = false
    private var catalogRevision = 0
    private var loadingSessionProgress = false
    private var checkedFinishedSessionIDs: Set<UUID> = []
    private var completedExerciseIDs: Set<UUID> = []

    init(auth: AuthService) {
        self.auth = auth
    }

    #if DEBUG
    init(samples: [HomeExercise], completedExerciseIDs: Set<UUID> = [], loaded: Bool = true,
         failure: PageLoadFailure? = nil, upcomingReviews: [RecallState] = []) {
        auth = nil
        exercises = samples
        self.completedExerciseIDs = completedExerciseIDs
        self.loaded = loaded
        error = failure
        self.upcomingReviews = upcomingReviews
    }
    #endif

    var concepts: [HomeConcept] {
        let grouped = Dictionary(grouping: exercises) { $0.exercise.concept_id }
        var seen = Set<UUID>()
        let cards = exercises.compactMap { exercise -> HomeConcept? in
            let id = exercise.exercise.concept_id
            guard seen.insert(id).inserted, let members = grouped[id] else { return nil }
            return HomeConcept(
                id: id,
                title: exercise.conceptTitle,
                subjectID: exercise.subjectID,
                subjectTitle: exercise.subjectTitle ?? exercise.sourceTitle,
                illustrationKey: exercise.illustrationKey,
                exercises: members,
                completedExerciseIDs: completedExerciseIDs
            )
        }

        let cardsBySubject = Dictionary(grouping: cards, by: \.subjectKey)
        var seenSubjects = Set<String>()
        let orderedCards = cards.flatMap { card in
            seenSubjects.insert(card.subjectKey).inserted ? cardsBySubject[card.subjectKey, default: []] : []
        }
        return orderedCards.enumerated().map { index, card in
            var card = card
            card.palette = .forConcept(at: index)
            return card
        }
    }

    func refreshAll(restartCatalog: Bool = false) async {
        async let catalog: Void = refresh(restart: restartCatalog)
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
                if existing == nil || (progress.lastActivityAt ?? .distantPast) > (existing?.lastActivityAt ?? .distantPast) {
                    progressByExercise[exerciseID] = progress
                }
            }
            try Task.checkCancellation()
            guard auth.hasSession else { return }
            checkedFinishedSessionIDs = checkedFinished
            completedExerciseIDs = completed
            sessionProgress = progressByExercise
        } catch {
            // Keep the last successfully fetched progress if a refresh fails.
        }
    }

    func refresh(restart: Bool = false) async {
        guard let auth, auth.hasSession, restart || !loading else { return }
        catalogRevision += 1
        let revision = catalogRevision
        loading = true
        defer { if revision == catalogRevision { loading = false } }
        do {
            let recallService = RecallService(auth: auth)
            async let dueRequest = recallService.due()
            async let upcomingRequest = recallService.upcoming()
            let sources: [SourceMaterial] = try await PracticeService(auth: auth).pages("sources/")
            let (dueStates, upcomingStates) = try await (dueRequest, upcomingRequest)
            let dueByConcept = Dictionary(dueStates.map { ($0.concept_id, $0) }, uniquingKeysWith: { first, _ in first })
            let knowledgeService = KnowledgeService(auth: auth)
            let service = ExerciseService(auth: auth)
            var catalog: [HomeExercise] = []
            var seen = Set<UUID>()
            for source in sources {
                try Task.checkCancellation()
                guard revision == catalogRevision else { return }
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
                    let subjectID = concept.flatMap { topics[$0.topic]?.subject } ?? due?.subject.id
                    let subject = subjectID.flatMap { subjects[$0] }
                    catalog.append(HomeExercise(
                        exercise: exercise,
                        sourceTitle: source.title.isEmpty ? "Practice" : source.title,
                        isAvailableNow: due != nil,
                        conceptTitle: concept?.title ?? due?.concept_title ?? "Practice concept",
                        subjectTitle: subject?.title ?? due?.subject.title,
                        subjectID: subjectID,
                        illustrationKey: subject?.illustration_key ?? due?.subject.illustration_key
                    ))
                }
            }
            try Task.checkCancellation()
            guard revision == catalogRevision, auth.hasSession else { return }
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
            let now = Date()
            var upcomingConcepts = Set(dueByConcept.keys)
            upcomingReviews = upcomingStates
                .sorted { $0.next_review_at < $1.next_review_at }
                .filter { $0.next_review_at > now && upcomingConcepts.insert($0.concept_id).inserted }
            loaded = true
            error = nil
        } catch {
            guard revision == catalogRevision, !Task.isCancelled, auth.hasSession else { return }
            self.error = PageLoadFailure(error)
        }
    }
}
