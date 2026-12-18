import SwiftUI

struct SourcePracticeView: View {
    let source: SourceMaterial
    let auth: AuthService
    let refresh: () async -> Void
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        Section("Practice") {
            switch source.exercise_status {
            case "completed":
                PracticeSessionButton("Start Practice") { PracticeSessionView(auth: auth, target: .source(source.id)) }
            case "failed", "pending", "processing":
                Text(source.exercise_status == "processing" ? "Exercises are processing. Retry only to recover an interrupted attempt; active generation is protected by the server." : "Knowledge is available. Exercise generation is incomplete.")
                Button("Retry exercise generation") {
                    guard !busy else { return }
                    busy = true; error = nil
                    Task {
                        defer { busy = false }
                        do { try await ExerciseService(auth: auth).retryGeneration(source.id) }
                        catch { self.error = learningError(error) }
                        await refresh()
                    }
                }.disabled(busy || source.knowledge_generated != true)
                Button("Check exercise status") { Task { await refresh() } }.disabled(busy)
            default:
                Text("Exercise status is unavailable. Check the source status or backend compatibility.")
            }
            if busy { ProgressView("Generating exercises…") }
            if let error { Text(error).foregroundStyle(RevioDesign.Colors.error) }
        }
    }
}
