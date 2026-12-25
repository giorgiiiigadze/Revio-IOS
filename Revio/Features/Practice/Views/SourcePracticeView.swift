import SwiftUI

struct SourcePracticeView: View {
    let source: SourceMaterial
    let auth: AuthService
    let refresh: () async -> Void
    @State private var busy = false
    @State private var error: String?
    @State private var addedExercises: Int?
    var body: some View {
        Section("Practice") {
            switch source.exercise_status {
            case "completed":
                PracticeSessionButton("Start Practice") { PracticeSessionView(auth: auth, target: .source(source.id)) }
                NavigationLink("View generated answers") {
                    APIList(service: KnowledgeService(auth: auth),
                            path: "sources/\(source.id.uuidString.lowercased())/exercises/answers/",
                            title: "Generated answers") { (exercise: GeneratedAnswer) in
                        VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
                            Text(exercise.question)
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            if let passage = exercise.passage { Text(passage) }
                            Text("Correct answer").font(.subheadline.weight(.semibold))
                            Text(exercise.correct_answer_text).textSelection(.enabled)
                            Text(exercise.explanation).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, RevioDesign.Spacing.small)
                    }
                }
                if source.additional_exercises_pending == true {
                    ProgressView("Adding more exercises…")
                    Text("You can start practicing now. New exercises will be available in a later session.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if source.can_generate_more_exercises == true {
                    Button("Generate more exercises") { Task { await generateMore() } }
                        .disabled(busy)
                }
                if let addedExercises {
                    if addedExercises == 0 { Text("This material has no additional exercises available.") }
                    else { Text("New exercises are ready to practice.") }
                }
            case "failed", "pending", "processing":
                Text(incompleteMessage(source.exercise_status))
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

    private func incompleteMessage(_ status: String?) -> LocalizedStringKey {
        switch status {
        case "processing":
            "Exercises are processing. Retry only to recover an interrupted attempt; active generation is protected by the server."
        case "failed":
            "Your knowledge is saved, but its exercises couldn’t be generated. If another source is still generating, wait for it to finish, then retry."
        default:
            "Knowledge is available. Exercise generation is incomplete."
        }
    }

    private func generateMore() async {
        guard !busy else { return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            addedExercises = try await ExerciseService(auth: auth).generateMore(source.id)
        } catch {
            self.error = learningError(error)
        }
        await refresh()
        NotificationCenter.default.post(name: .revioLearningChanged, object: auth)
    }
}

private struct GeneratedAnswer: Decodable, Identifiable {
    let id: UUID
    let question: String
    let passage: String?
    let correct_answer_text: String
    let explanation: String
}
