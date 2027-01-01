import Foundation
import Observation

private struct HomeCatalogEntry: Decodable {
    let exercise: Exercise
    let source_title: String
    let concept_title: String
    let subject_title: String
    let subject_id: UUID
    let illustration_key: String?
}

private struct HomeProgressResponse: Decodable {
    struct Session: Decodable {
        let session_id: UUID
        let exercise_id: UUID
        let total_exercises: Int
        let remaining_exercises: Int
        let last_activity_at: Date?
    }

    let completed_exercise_ids: [UUID]
    let sessions: [Session]
}

@MainActor
@Observable
final class ExerciseHomeModel {
    let auth: AuthService?
    private(set) var exercises: [HomeExercise] = []
    private(set) var upcomingReviews: [RecallState] = []
    private(set) var sessionProgress: [UUID: CoverSessionProgress] = [:]
    /// Nil until it first loads. A failed update keeps the last total and never blocks Home.
    private(set) var xpTotal: Int?
    private(set) var level: XPLevel?
    /// Lights the flame in the header. A failed update keeps the last value.
    private(set) var hasStudiedToday = false
    private(set) var loading = false
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    private var catalogReady = false
    private var recallsReady = false
    private var progressReady = false
    private var catalogError: PageLoadFailure?
    private var recallError: PageLoadFailure?
    private var progressError: PageLoadFailure?
    private var catalogInvalidated = true
    private var liveInvalidated = true
    private var xpInvalidated = true
    private var lastCatalogRefresh: Date?
    private var lastLiveRefresh: Date?
    private var dueByConcept: [UUID: RecallState] = [:]
    /// Concepts that became due since the last refresh. The first load never counts.
    private(set) var newlyDue: [DueConcept] = []
    private var legacySessions: [UUID: PracticeSession] = [:]
    private var completedExerciseIDs: Set<UUID> = []

    var loaded: Bool { catalogReady && recallsReady && progressReady }
    var error: PageLoadFailure? { catalogError ?? recallError ?? progressError }
    /// True once any concept has a recall, whether it is due now or scheduled for later.
    var hasScheduledRecalls: Bool { !dueByConcept.isEmpty || !upcomingReviews.isEmpty }
    var dueConceptIDs: Set<UUID> { Set(dueByConcept.keys) }
    var reviewDatesByConcept: [UUID: Date] {
        var dates = dueByConcept.mapValues(\.next_review_at)
        for review in upcomingReviews { dates[review.concept_id] = review.next_review_at }
        return dates
    }
    var refreshErrorTitle: String {
        if catalogError != nil { return "Couldn’t update exercises" }
        if recallError != nil { return "Couldn’t update reviews" }
        return "Couldn’t update progress"
    }

    init(auth: AuthService) {
        self.auth = auth
    }

    #if DEBUG
    init(samples: [HomeExercise], completedExerciseIDs: Set<UUID> = [], loaded: Bool = true,
         failure: PageLoadFailure? = nil, upcomingReviews: [RecallState] = [], xpTotal: Int? = nil, hasStudiedToday: Bool = false) {
        auth = nil
        exercises = samples
        self.completedExerciseIDs = completedExerciseIDs
        catalogReady = loaded
        recallsReady = loaded
        progressReady = loaded
        catalogError = failure
        self.upcomingReviews = upcomingReviews
        self.xpTotal = xpTotal
        level = xpTotal.map { XPLevel(total: $0) }
        self.hasStudiedToday = hasStudiedToday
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

    func recommendedExercise(in concepts: [HomeConcept]) -> HomeExercise? {
        let reviewDates = reviewDatesByConcept
        let dueConcepts = concepts
            .filter { $0.dueCount > 0 }
            .sorted {
                let firstDate = reviewDates[$0.id] ?? .distantFuture
                let secondDate = reviewDates[$1.id] ?? .distantFuture
                if firstDate == secondDate { return $0.id.uuidString < $1.id.uuidString }
                return firstDate < secondDate
            }

        guard let concept = dueConcepts.first else { return nil }
        let dueExercises = concept.exercises.filter(\.isAvailableNow)
        return dueExercises.first { sessionProgress[$0.id] != nil }
            ?? dueExercises.first { !concept.completedExerciseIDs.contains($0.id) }
            ?? dueExercises.first
    }

    func invalidateCatalog() {
        catalogInvalidated = true
    }

    func invalidateLiveData() {
        liveInvalidated = true
        xpInvalidated = true
    }

    func refreshAll(restartCatalog: Bool = false, force: Bool = true) async {
        guard let auth, auth.hasSession else { return }
        if restartCatalog { invalidateCatalog() }
        if force { invalidateLiveData() }
        if loading {
            // The running refresh starts over for the new request, so pulling to refresh waits for it.
            if force || restartCatalog { await refreshTask?.value }
            return
        }

        let now = Date()
        guard needsLiveRefresh(at: now) || needsCatalogRefresh(at: now) else { return }
        loading = true
        // Home and Library share this refresh. Switching tabs cancels the caller, so the work
        // runs in its own task; otherwise the next tab would skip it and keep stale data.
        let refresh = Task {
            defer { loading = false; refreshTask = nil }
            repeat {
                let fetchCatalog = needsCatalogRefresh(at: .now)
                let refreshLive = needsLiveRefresh(at: .now)
                catalogInvalidated = false
                liveInvalidated = false
                async let catalog: Void = fetchCatalog ? refreshCatalog(auth: auth) : ()
                async let live: Void = refreshLive ? refreshLiveData(auth: auth) : ()
                _ = await (catalog, live)
            } while (catalogInvalidated || liveInvalidated) && auth.hasSession
        }
        refreshTask = refresh
        await refresh.value
    }

    /// Loads Home for launch. XP and the streak only get a moment longer than the rest, so a slow
    /// answer to either never holds the launch screen; they fill in once they arrive.
    func loadForLaunch(grace: Duration = .seconds(1)) async {
        let clock = ContinuousClock()
        var finished = false
        var deadline: ContinuousClock.Instant?
        Task {
            await refreshAll()
            finished = true
        }
        while !finished, error == nil, !Task.isCancelled {
            if loaded {
                let limit = deadline ?? clock.now + grace
                if clock.now >= limit { return }
                deadline = limit
            }
            try? await Task.sleep(for: .milliseconds(30))
        }
    }

    private func needsCatalogRefresh(at date: Date) -> Bool {
        if catalogInvalidated || catalogError != nil { return true }
        return lastCatalogRefresh.map { date.timeIntervalSince($0) >= 300 } ?? true
    }

    private func needsLiveRefresh(at date: Date) -> Bool {
        if liveInvalidated { return true }
        return lastLiveRefresh.map { date.timeIntervalSince($0) >= 30 } ?? true
    }

    private func refreshLiveData(auth: AuthService) async {
        async let recalls: Void = refreshRecalls(auth: auth)
        async let progress: Void = refreshSessionProgress(auth: auth)
        async let xp: Void = refreshXP(auth: auth)
        async let streak: Void = refreshStreak(auth: auth)
        _ = await (recalls, progress, xp, streak)
        if auth.hasSession { lastLiveRefresh = .now }
    }

    private func refreshCatalog(auth: AuthService) async {
        do {
            let catalog: [HomeExercise]
            do {
                let entries: [HomeCatalogEntry] = try await PracticeService(auth: auth).pages("home/catalog/", maxPages: nil)
                catalog = entries.map { entry in
                    HomeExercise(exercise: entry.exercise, sourceTitle: entry.source_title.isEmpty ? "Practice" : entry.source_title,
                                 conceptTitle: entry.concept_title, subjectTitle: entry.subject_title,
                                 subjectID: entry.subject_id, illustrationKey: entry.illustration_key)
                }
            } catch let error as APIError where error.status == 404 {
                // Older development servers expose the individual source endpoints.
                catalog = try await legacyCatalog(auth: auth)
            }

            try Task.checkCancellation()
            guard auth.hasSession else { return }
            var seen = Set<UUID>()
            let supported = catalog.filter {
                switch $0.exercise.content {
                case .invalid, .unsupported: return false
                default: return seen.insert($0.id).inserted
                }
            }

            // Alternate badges while preserving each badge's exercise order.
            var badgePositions: [String: Int] = [:]
            let ranked = supported.enumerated().map { index, item in
                let badge = item.sourceTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let position = badgePositions[badge, default: 0]
                badgePositions[badge] = position + 1
                return (item: item, position: position, originalIndex: index)
            }
            exercises = ranked.sorted {
                if $0.position == $1.position { return $0.originalIndex < $1.originalIndex }
                return $0.position < $1.position
            }.map(\.item)
            applyRecallAvailability()
            catalogReady = true
            catalogError = nil
            lastCatalogRefresh = .now
        } catch {
            guard auth.hasSession else { return }
            catalogError = PageLoadFailure(error)
        }
    }

    private func refreshRecalls(auth: AuthService) async {
        do {
            let service = RecallService(auth: auth)
            async let dueRequest = service.due()
            async let upcomingRequest = service.upcoming()
            let (due, upcoming) = try await (dueRequest, upcomingRequest)
            try Task.checkCancellation()
            guard auth.hasSession else { return }

            if recallsReady {
                var known = dueConceptIDs
                let added = due.filter { known.insert($0.concept_id).inserted }
                    .map { DueConcept(id: $0.concept_id, title: $0.concept_title) }
                if newlyDue != added { newlyDue = added }
            }
            dueByConcept = Dictionary(due.map { ($0.concept_id, $0) }, uniquingKeysWith: { first, _ in first })
            applyRecallAvailability()
            let now = Date()
            var upcomingConcepts = Set(dueByConcept.keys)
            upcomingReviews = upcoming.sorted { $0.next_review_at < $1.next_review_at }
                .filter { $0.next_review_at > now && upcomingConcepts.insert($0.concept_id).inserted }
            recallsReady = true
            recallError = nil
        } catch {
            guard !Task.isCancelled, auth.hasSession else { return }
            recallError = PageLoadFailure(error)
        }
    }

    /// The total only changes when a session ends, so routine refreshes skip it.
    private func refreshXP(auth: AuthService) async {
        guard xpInvalidated else { return }
        xpInvalidated = false
        do {
            let progress = try await PracticeService(auth: auth).progress()
            guard auth.hasSession else { return }
            xpTotal = progress.xp_total
            level = progress.level
        } catch {
            xpInvalidated = true
        }
    }

    /// Unlike XP, this also changes at midnight, so every refresh reads it.
    private func refreshStreak(auth: AuthService) async {
        guard let summary = try? await StreakService(auth: auth).summary(), auth.hasSession else { return }
        hasStudiedToday = summary.studied_today
    }

    private func applyRecallAvailability() {
        exercises = exercises.map { exercise in
            var updated = exercise
            let due = dueByConcept[exercise.exercise.concept_id]
            updated.isAvailableNow = due != nil
            if let due {
                if updated.conceptTitle == "Practice concept" { updated.conceptTitle = due.concept_title }
                if updated.subjectTitle == nil { updated.subjectTitle = due.subject.title }
                if updated.subjectID == nil { updated.subjectID = due.subject.id }
                if updated.illustrationKey == nil { updated.illustrationKey = due.subject.illustration_key }
            }
            return updated
        }
    }

    private func refreshSessionProgress(auth: AuthService) async {
        do {
            var completed = Set<UUID>()
            var progress: [UUID: CoverSessionProgress] = [:]
            do {
                let response: HomeProgressResponse = try await PracticeService(auth: auth).read("home/progress/")
                completed = Set(response.completed_exercise_ids)
                for session in response.sessions {
                    guard session.total_exercises > 0,
                          (0...session.total_exercises).contains(session.remaining_exercises) else {
                        throw URLError(.badServerResponse)
                    }
                    let cover = CoverSessionProgress(sessionID: session.session_id,
                                                     remainingExercises: session.remaining_exercises,
                                                     lastActivityAt: session.last_activity_at)
                    insertProgress(cover, for: session.exercise_id, into: &progress)
                }
            } catch let error as APIError where error.status == 404 {
                (completed, progress) = try await legacyProgress(auth: auth)
            }
            try Task.checkCancellation()
            guard auth.hasSession else { return }
            completedExerciseIDs = completed
            sessionProgress = progress
            progressReady = true
            progressError = nil
        } catch {
            guard !Task.isCancelled, auth.hasSession else { return }
            progressError = PageLoadFailure(error)
        }
    }

    private func insertProgress(_ cover: CoverSessionProgress, for exerciseID: UUID,
                                into progress: inout [UUID: CoverSessionProgress]) {
        if let existing = progress[exerciseID],
           (existing.lastActivityAt ?? .distantPast) >= (cover.lastActivityAt ?? .distantPast) { return }
        progress[exerciseID] = cover
    }

    private func legacyCatalog(auth: AuthService) async throws -> [HomeExercise] {
        let sources: [SourceMaterial] = try await PracticeService(auth: auth).pages("sources/")
        let knowledgeService = KnowledgeService(auth: auth)
        let service = ExerciseService(auth: auth)
        var catalog: [HomeExercise] = []
        var seen = Set<UUID>()
        for source in sources {
            try Task.checkCancellation()
            let sourceExercises = try await service.exercises(.source(source.id)).filter {
                switch $0.content {
                case .invalid, .unsupported: return false
                default: return seen.insert($0.id).inserted
                }
            }
            guard !sourceExercises.isEmpty else { continue }
            let knowledge = try await knowledgeService.knowledge(source.id)
            let concepts = Dictionary(knowledge.concepts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let topics = Dictionary(knowledge.topics.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let subjects = Dictionary(knowledge.subjects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for exercise in sourceExercises {
                let concept = concepts[exercise.concept_id]
                let subjectID = concept.flatMap { topics[$0.topic]?.subject }
                let subject = subjectID.flatMap { subjects[$0] }
                catalog.append(HomeExercise(exercise: exercise, sourceTitle: source.title.isEmpty ? "Practice" : source.title,
                                            conceptTitle: concept?.title ?? "Practice concept",
                                            subjectTitle: subject?.title, subjectID: subjectID,
                                            illustrationKey: subject?.illustration_key))
            }
        }
        return catalog
    }

    private func legacyProgress(auth: AuthService) async throws -> (Set<UUID>, [UUID: CoverSessionProgress]) {
        let api = PracticeService(auth: auth)
        let history: [SessionHistory] = try await api.pages("practice/sessions/", maxPages: nil)
        var completed = Set<UUID>()
        var progress: [UUID: CoverSessionProgress] = [:]
        for entry in history {
            try Task.checkCancellation()
            let session: PracticeSession
            if let saved = legacySessions[entry.id], saved.status == entry.status,
               saved.lastActivityAt == entry.lastActivityAt {
                session = saved
            } else {
                session = try await api.session(entry.id)
                legacySessions[entry.id] = session
            }
            completed.formUnion(session.exercises.lazy.filter { $0.attempt?.completed == true }.map(\.id))
            if session.status == "in_progress", session.scope_type != "exercise", session.hasStarted, let exerciseID = session.resumeExerciseID {
                insertProgress(CoverSessionProgress(session: session), for: exerciseID, into: &progress)
            }
        }
        let ids = Set(history.map(\.id))
        legacySessions = legacySessions.filter { ids.contains($0.key) }
        return (completed, progress)
    }
}
