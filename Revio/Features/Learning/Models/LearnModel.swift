import Foundation
import Observation

@MainActor @Observable
final class LearnModel {
    enum Phase: Equatable { case idle, submitting, processing, loading, completed, failed }
    struct ProcessingOutcome: Equatable {
        let id = UUID()
        /// Nil when processing failed.
        let conceptCount: Int?
    }
    var text = ""
    var type: SourceType = .text
    var phase: Phase = .idle
    var source: SourceMaterial?
    var knowledge: SourceKnowledge?
    var error: String?
    var busy = false
    var revision = 0
    /// How the last processing of new notes ended. Reopening an old source does not change it.
    private(set) var lastOutcome: ProcessingOutcome?
    /// Counts finished background generations of extra exercises.
    private(set) var finishedAdditionalExercises = 0
    private var operation = 0
    private var deletedConceptIDs: Set<UUID> = []
    @ObservationIgnored private var logoutObserver: NSObjectProtocol?
    let service: KnowledgeService

    init(service: KnowledgeService) {
        self.service = service
        logoutObserver = NotificationCenter.default.addObserver(forName: .revioSessionCleared, object: nil, queue: nil) { [weak self] notification in
            MainActor.assumeIsolated {
                guard let self, let auth = notification.object as? AuthService, auth === self.service.auth else { return }
                self.deletedConceptIDs.removeAll()
                self.reset()
            }
        }
    }
    deinit { if let logoutObserver { NotificationCenter.default.removeObserver(logoutObserver) } }
    var valid: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    /// The most characters the server accepts for one source.
    static let maximumTextLength = 30_000

    /// Adds a copied note to the draft. A note too long to send stays out of the field, where
    /// laying it out could freeze the screen.
    func addCopiedNote(_ note: String) {
        guard !busy, source == nil, !note.isEmpty else { return }
        let combined = valid ? text + "\n\n" + note : note
        // The server counts Unicode scalars, not visible characters.
        guard combined.unicodeScalars.count <= Self.maximumTextLength else {
            error = "That note is too long. Revio can read up to \(Self.maximumTextLength.formatted()) characters at a time, so copy a shorter part."
            return
        }
        error = nil
        type = .text
        text = combined
    }
    private func check(_ version: Int) throws {
        try Task.checkCancellation()
        guard operation == version, service.auth.hasSession else { throw CancellationError() }
    }
    func submit() async {
        guard !busy, valid, source == nil else { return }
        operation += 1
        let version = operation
        busy = true; error = nil; phase = .submitting
        defer { if operation == version { busy = false } }
        do {
            let created = try await service.create(type: type, text: text.trimmingCharacters(in: .whitespacesAndNewlines))
            try check(version); source = created
            try await process(created.id, version)
        } catch let error as APIError where error.status == 422 && source != nil {
            fail(error, version)
            returnToDraft(version)
        } catch { fail(error, version) }
    }
    /// The server found nothing to teach, so retrying the same source would not help.
    /// Lets go of it but keeps the text, ready to be changed and sent again.
    private func returnToDraft(_ version: Int) {
        guard operation == version, service.auth.hasSession else { return }
        source = nil
        error = type == .prompt
            ? "Revio couldn’t make a lesson from that. Try a topic, like “How photosynthesis works”."
            : "There isn’t enough in these notes for a lesson. Add more detail, or ask Revio about the topic instead."
    }
    private func process(_ id: UUID, _ version: Int) async throws {
        phase = .processing
        do { try await service.process(id) }
        catch {
            let current = try await service.source(id)
            try check(version); source = current
            if current.status != .completed && current.knowledge_generated != true { throw error }
        }
        try check(version)
        try await loadKnowledge(id, version)
        lastOutcome = ProcessingOutcome(conceptCount: knowledge?.concepts.count ?? 0)
    }
    private func loadKnowledge(_ id: UUID, _ version: Int) async throws {
        phase = .loading
        let current = try await service.source(id)
        var loaded = try await service.knowledge(id)
        try check(version)
        loaded.concepts.removeAll { deletedConceptIDs.contains($0.id) }
        source = current; knowledge = loaded
        phase = .completed; revision += 1
    }
    /// The source whose extra exercises are still being generated in the background.
    var additionalExercisesSourceID: UUID? {
        source?.additional_exercises_pending == true ? source?.id : nil
    }

    /// Reads the source until its background exercises finish. Never starts generation.
    func waitForAdditionalExercises(checkingEvery interval: Duration = .seconds(5)) async {
        guard let id = additionalExercisesSourceID else { return }
        while additionalExercisesSourceID == id {
            do { try await Task.sleep(for: interval) } catch { return }
            guard additionalExercisesSourceID == id else { return }
            guard !busy else { continue }
            let version = operation
            do {
                let current = try await service.source(id)
                try Task.checkCancellation()
                // A newer action may have replaced the source while this request was running.
                guard operation == version, service.auth.hasSession else { continue }
                source = current
            } catch let error as APIError where error.status == 404 {
                return
            } catch {
                // A missed check is harmless; the next one catches up.
                continue
            }
            if additionalExercisesSourceID == nil {
                if source?.exercise_status != "failed" { finishedAdditionalExercises += 1 }
                NotificationCenter.default.post(name: .revioLearningChanged, object: service.auth)
            }
        }
    }
    func deleteConcept(_ id: UUID) async throws {
        try await service.deleteConcept(id)
        deletedConceptIDs.insert(id)
        knowledge?.concepts.removeAll { $0.id == id }
        NotificationCenter.default.post(name: .revioLearningChanged, object: service.auth)
    }
    func recover(_ existing: SourceMaterial? = nil, retry: Bool = false) async {
        guard let id = (existing ?? source)?.id else { return }
        let switching = source?.id != id
        guard !busy || switching else { return }
        operation += 1
        let version = operation
        if switching { knowledge = nil; source = existing }
        busy = true; error = nil
        defer { if operation == version { busy = false } }
        do {
            let current = try await service.source(id)
            try check(version); source = current
            if current.status == .completed || current.knowledge_generated == true { try await loadKnowledge(id, version) }
            else if retry { try await process(id, version) }
            else {
                phase = .failed
                error = current.status == .processing
                    ? "This source is processing. Check again or explicitly retry to recover an interrupted attempt; active work is protected by the server."
                    : (savedSourceError ?? "This source has not completed. You can retry processing this source.")
            }
        } catch { fail(error, version) }
    }
    func reset() {
        operation += 1; busy = false
        source = nil; knowledge = nil; error = nil; text = ""; phase = .idle
    }
    private var savedSourceError: String? {
        guard source?.status == .failed, let message = source?.error_message, !message.isEmpty else { return nil }
        return message
    }

    private func fail(_ error: Error, _ version: Int) {
        guard operation == version, service.auth.hasSession else { return }
        if phase == .submitting || phase == .processing { lastOutcome = ProcessingOutcome(conceptCount: nil) }
        phase = .failed
        self.error = savedSourceError ?? learningError(error)
    }
}
