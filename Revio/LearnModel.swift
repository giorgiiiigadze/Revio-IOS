import Foundation
import Observation

@MainActor @Observable
final class LearnModel {
    enum Phase: Equatable { case idle, submitting, processing, loading, completed, failed }
    var text = ""
    var type: SourceType = .text
    var phase: Phase = .idle
    var source: SourceMaterial?
    var knowledge: SourceKnowledge?
    var error: String?
    var busy = false
    var revision = 0
    let service: KnowledgeService

    init(service: KnowledgeService) { self.service = service }
    var valid: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    func submit() async {
        guard !busy, valid, source == nil else { return }
        busy = true
        error = nil
        phase = .submitting
        defer { busy = false }
        do {
            source = try await service.create(type: type, text: text.trimmingCharacters(in: .whitespacesAndNewlines))
            try await process()
        } catch { fail(error) }
    }
    private func process() async throws {
        guard let source else { return }
        phase = .processing
        do { try await service.process(source.id) }
        catch {
            // The synchronous POST may have committed after a transport interruption.
            self.source = try await service.source(source.id)
            if self.source?.status != .completed { throw error }
        }
        try await loadKnowledge()
    }
    private func loadKnowledge() async throws {
        guard let source else { return }
        phase = .loading
        self.source = try await service.source(source.id)
        knowledge = try await service.knowledge(source.id)
        phase = .completed
        revision += 1
    }
    func recover(_ existing: SourceMaterial? = nil, retry: Bool = false) async {
        guard !busy, let id = (existing ?? source)?.id else { return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            source = try await service.source(id)
            if source?.status == .completed { try await loadKnowledge() }
            else if retry, source?.status == .pending || source?.status == .failed { try await process() }
            else {
                phase = .failed
                error = source?.status == .processing
                    ? "This source is still processing. Check its status again shortly."
                    : "This source has not completed. You can retry processing this source."
            }
        } catch { fail(error) }
    }
    func reset() {
        guard !busy else { return }
        source = nil; knowledge = nil; error = nil; text = ""; phase = .idle
    }
    private func fail(_ error: Error) { phase = .failed; self.error = learningError(error) }
}
