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
                NavigationLink("Start Practice") { PracticeSessionView(auth: auth, target: .source(source.id)) }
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
            if let error { Text(error).foregroundStyle(.red) }
        }
    }
}

struct PracticeSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: PracticeSessionModel
    @State private var confirmingDiscard = false
    init(auth: AuthService, target: PracticeTarget) {
        _model = State(initialValue: PracticeSessionModel(service: ExerciseService(auth: auth), target: target))
    }
    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if model.isLoading { ProgressView("Loading all exercises…") }
                else if let error = model.error {
                    Text(error)
                    Button("Retry loading exercises") { Task { await model.load() } }
                } else if model.isCompleted {
                    PracticeCompletionView(answered: model.responses.count, skipped: model.skipped.count, total: model.exercises.count) { dismiss() }
                } else if let exercise = model.current {
                    ProgressView(value: model.progress)
                    Text("Exercise \(model.index + 1) of \(model.exercises.count)")
                    Text(exercise.exercise_type.replacingOccurrences(of: "_", with: " ").capitalized).font(.headline)
                    Text(exercise.question).font(.title2)
                    switch exercise.content {
                    case .multipleChoice(let options): MultipleChoiceExerciseView(options: options, answer: $model.answer)
                    case .flashcard: FlashcardExerciseView()
                    case .fillInBlank(let sentence): FillInBlankExerciseView(sentence: sentence, answer: $model.answer)
                    case .activeRecall: ActiveRecallExerciseView(answer: $model.answer)
                    case .unsupported: Text("This exercise type is not supported yet. You can skip it.")
                    case .invalid: Text("This exercise has invalid content. You can skip it.")
                    }
                    Button("Continue") { model.advance() }.buttonStyle(.borderedProminent).disabled(!model.canContinue)
                    Button("Skip exercise") { model.advance(skip: true) }
                    Text("Responses stay in this session only and are not graded.").font(.footnote)
                } else {
                    Text("No exercises are available yet.")
                    Button("Check again") { Task { await model.load() } }
                }
            }.padding()
        }
        .navigationTitle("Practice")
        .navigationBarBackButtonHidden()
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", action: close) } }
        .alert("Discard this practice session?", isPresented: $confirmingDiscard) {
            Button("Keep practicing", role: .cancel) {}
            Button("Discard session", role: .destructive) { dismiss() }
        } message: {
            Text("Your answers and progress in this session will be lost.")
        }
        .task { await model.load() }
        .onChange(of: model.service.auth.hasSession) { _, active in if !active { model.clear(); dismiss() } }
        .onDisappear { model.clear() }
    }

    private func close() {
        let hasProgress = model.index > 0 || !model.answer.isEmpty
        if hasProgress && !model.isCompleted {
            confirmingDiscard = true
        } else {
            dismiss()
        }
    }
}
struct MultipleChoiceExerciseView: View {
    let options: [ExerciseOption]
    @Binding var answer: String
    var body: some View {
        ForEach(options) { option in
            Button { answer = option.id } label: {
                HStack { Image(systemName: answer == option.id ? "largecircle.fill.circle" : "circle"); Text(option.text); Spacer() }
                    .padding()
            }.buttonStyle(.bordered)
                .accessibilityAddTraits(answer == option.id ? .isSelected : [])
        }
    }
}
struct FlashcardExerciseView: View {
    var body: some View {
        VStack { Text("Think through your answer."); Text("Answer reveals are not available yet. Skip this card to continue.") }
            .padding().frame(maxWidth: .infinity).background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
}
struct FillInBlankExerciseView: View {
    let sentence: String
    @Binding var answer: String
    var body: some View {
        Text(sentence.replacingOccurrences(of: "{{blank}}", with: "______"))
        TextField("Missing word or phrase", text: $answer, axis: .vertical).textFieldStyle(.roundedBorder)
    }
}
struct ActiveRecallExerciseView: View {
    @Binding var answer: String
    var body: some View {
        Text("Explain in your own words.")
        TextEditor(text: $answer).frame(minHeight: 180).border(.secondary)
            .accessibilityLabel("Your explanation")
    }
}
struct PracticeCompletionView: View {
    let answered: Int
    let skipped: Int
    let total: Int
    let done: () -> Void
    var body: some View {
        Text("Session complete").font(.title)
        Text("Answered: \(answered)\nSkipped: \(skipped)\nTotal presented: \(total)")
        Text("This was a temporary practice session. Answers were not evaluated or saved as learning progress.")
        Button("Return") { done() }.buttonStyle(.borderedProminent)
    }
}
