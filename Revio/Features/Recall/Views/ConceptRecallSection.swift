import SwiftUI

struct ConceptRecallSection: View {
    let conceptID: UUID
    let auth: AuthService
    @Environment(\.scenePhase) private var phase
    @State private var recall: ConceptRecall?
    @State private var history: [RecallReview] = []
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        Section {
            if let recall {
                if let state = recall.recall_state {
                    if let last = state.last_reviewed_at { Text("Last reviewed: \(last.formatted(date: .abbreviated, time: .shortened))") }
                    Text("Next recall: \(state.next_review_at.formatted(date: .abbreviated, time: .shortened))")
                    if state.next_review_at <= .now {
                        PracticeSessionButton("Start due recall") { PracticeSessionView(auth: auth, launch: .recall(.concept(conceptID))) }
                    } else { Text("Scheduled for later") }
                } else { Text("No recall schedule yet. Complete practice with an answer to start scheduling recalls.") }
            }
            if busy { ProgressView("Loading recall information…") }
            if let error { Text(error); Button("Retry recall information") { Task { await load() } } }
        } header: {
            // The header always exists, so loading does not depend on the section having rows.
            Text("Recall schedule")
                .task {
                    while !Task.isCancelled {
                        if phase == .active { await load() }
                        do { try await Task.sleep(for: .seconds(30)) } catch { return }
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await load() } }
                .onChange(of: phase) { _, value in if value == .active { Task { await load() } } }
        }
        if !history.isEmpty {
            Section("Previous reviews") {
                ForEach(history) { review in
                    VStack(alignment: .leading) {
                        Text(review.reviewed_at, format: .dateTime.month().day().year().hour().minute())
                        Text("Recall rating: \(review.rating.capitalized)").font(.subheadline)
                    }
                }
            }
        }
    }
    private func load() async {
        guard !busy, auth.hasSession else { return }
        busy = true; error = nil
        defer { busy = false }
        do {
            let service = RecallService(auth: auth)
            async let recall = service.concept(conceptID)
            async let history = service.history(conceptID)
            let values = try await (recall, history)
            guard auth.hasSession, !Task.isCancelled else { return }
            self.recall = values.0; self.history = values.1
        } catch { if !Task.isCancelled && auth.hasSession { self.error = learningError(error) } }
    }
}
