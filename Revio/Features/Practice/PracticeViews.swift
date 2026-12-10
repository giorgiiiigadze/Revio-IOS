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
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: PracticeSessionModel
    @State private var confirmingAbandon = false
    init(auth: AuthService, target: PracticeTarget) {
        _model = State(initialValue: PracticeSessionModel(auth: auth, launch: .practice(target)))
    }
    init(auth: AuthService, launch: SessionLaunch) {
        _model = State(initialValue: PracticeSessionModel(auth: auth, launch: launch))
    }
    init(auth: AuthService, exercise: Exercise, conceptExerciseCount: Int) {
        _model = State(initialValue: PracticeSessionModel(
            auth: auth,
            launch: .practice(.concept(exercise.concept_id)),
            preferredExercise: (exercise.id, min(conceptExerciseCount, 50))
        ))
    }
    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: RevioDesign.Spacing.large) {
                if let result = model.result, model.isCompleted {
                    PracticeCompletionView(result: result) { dismiss() }
                } else if model.isAbandoned {
                    Text("This session was ended. Your recorded answers are saved.")
                    Button("Return") { dismiss() }
                } else {
                    if let exercise = model.current {
                        ProgressView(value: model.progress)
                        Text("Exercise \(model.index + 1) of \(model.exercises.count)").font(.subheadline)
                        Text(exercise.exercise_type.replacingOccurrences(of: "_", with: " ").capitalized).font(.headline)
                        Text(exercise.question).font(.title2)
                        exerciseContent(exercise)
                        if let feedback = model.feedback {
                            ExerciseFeedbackView(attempt: feedback)
                            Button("Continue") { model.continueAfterFeedback() }.buttonStyle(RevioPrimaryButtonStyle())
                        } else if model.pending {
                            ProgressView("Your answer is being evaluated…")
                            Button("Check evaluation") { Task { await model.recover() } }
                            Button("Recover stalled evaluation") { Task { await model.submit(retryFailed: true) } }
                            Text("The server will only restart an evaluation after its processing lease expires.").font(.footnote)
                        } else if model.failed {
                            Text("Evaluation could not finish. Your answer is saved and has not been marked incorrect.")
                            Button("Retry saved evaluation") { Task { await model.submit(retryFailed: true) } }
                        } else if model.needsRecovery {
                            Text("Check the saved session before continuing.")
                            Button("Recover session") { Task { await model.recover() } }
                        } else {
                            if model.canRetrySubmission {
                                Button("Retry saved answer") { Task { await model.submit() } }.buttonStyle(RevioPrimaryButtonStyle())
                            } else if exercise.exercise_type != "flashcard" {
                                Button("Check answer") { Task { await model.submit() } }
                                    .buttonStyle(RevioPrimaryButtonStyle()).disabled(!model.canContinue)
                            }
                            Button("Skip exercise") { Task { await model.skip() } }
                                .disabled(model.inputLocked)
                        }
                    } else if model.readyToComplete {
                        Text("All exercises are resolved. Finish to save your results and schedule recalls.")
                        Button("Finish session") { Task { await model.finish() } }.buttonStyle(RevioPrimaryButtonStyle())
                    } else if model.session == nil && !model.isLoading {
                        Button("Open or recover session") { Task { await model.load() } }
                    }
                    if let error = model.error {
                        Text(error).foregroundStyle(RevioDesign.Colors.error)
                        if model.session != nil { Button("Refresh saved session") { Task { await model.recover() } } }
                    }
                    if model.isLoading { ProgressView("Saving or retrieving learning progress…") }
                }
            }.padding()
                .disabled(model.isLoading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(RevioDesign.Colors.background.ignoresSafeArea())
        .navigationTitle("Practice")
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Save and close", systemImage: "xmark") { dismiss() }.disabled(model.isLoading) }
            ToolbarItem(placement: .secondaryAction) {
                if model.session != nil && !model.isCompleted && !model.isAbandoned {
                    Button("End session", role: .destructive) { confirmingAbandon = true }.disabled(model.isLoading || model.pending)
                }
            }
        }
        .confirmationDialog("End this session?", isPresented: $confirmingAbandon) {
            Button("End session", role: .destructive) { Task { await model.finish(abandon: true) } }
        } message: { Text("Recorded answers remain saved. This session will no longer accept answers.") }
        .task { await model.load() }
        .task(id: model.pending) {
            while model.pending && !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(3)) } catch { return }
                await model.recover()
                if model.error != nil { return }
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active && model.session != nil { Task { await model.recover() } } }
        .onChange(of: model.service.auth.hasSession) { _, active in if !active { dismiss() } }
    }
    @ViewBuilder private func exerciseContent(_ exercise: Exercise) -> some View {
        @Bindable var model = model
        switch exercise.content {
        case .multipleChoice(let options):
            MultipleChoiceExerciseView(options: options, answer: $model.answer, correctOption: model.feedback?.correct_answer?.option_id)
                .disabled(model.inputLocked)
        case .flashcard:
            FlashcardExerciseView(answer: model.row?.correct_answer?.displayText, explanation: model.row?.explanation,
                revealed: model.row?.revealed_at != nil, busy: model.isLoading || model.inputLocked,
                reveal: { Task { await model.reveal() } }, rate: { rating in Task { await model.submit(rating: rating) } })
        case .fillInBlank(let sentence): FillInBlankExerciseView(sentence: sentence, answer: $model.answer).disabled(model.inputLocked)
        case .activeRecall: ActiveRecallExerciseView(answer: $model.answer).disabled(model.inputLocked)
        case .unsupported, .invalid: Text("This exercise cannot be displayed. You can skip it.")
        }
    }
}
struct MultipleChoiceExerciseView: View {
    let options: [ExerciseOption]
    @Binding var answer: String
    var correctOption: String? = nil
    var body: some View {
        ForEach(options) { option in
            Button { answer = option.id } label: {
                HStack {
                    Image(systemName: correctOption == option.id ? "checkmark.circle.fill" : answer == option.id ? "largecircle.fill.circle" : "circle")
                    Text(option.text); Spacer()
                }.padding()
                    .foregroundStyle(correctOption == option.id ? RevioDesign.Colors.success : correctOption != nil && answer == option.id ? RevioDesign.Colors.error : RevioDesign.Colors.textPrimary)
            }.buttonStyle(.bordered)
                .accessibilityAddTraits(answer == option.id ? .isSelected : [])
                .accessibilityValue(correctOption == option.id ? "Correct option" : correctOption != nil && answer == option.id ? "Your incorrect selection" : "")
        }
    }
}
struct FlashcardExerciseView: View {
    let answer: String?
    let explanation: String?
    let revealed: Bool
    let busy: Bool
    let reveal: () -> Void
    let rate: (FlashcardRating) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            Text("Try to recall the answer before revealing it.")
            if revealed {
                if let answer { Text(answer).font(.headline) }
                if let explanation { Text(explanation) }
                Text("How easily did you remember? This is your self-assessment.").font(.subheadline)
                ForEach(FlashcardRating.allCases, id: \.self) { rating in
                    Button(rating.rawValue.capitalized) { rate(rating) }.buttonStyle(.bordered).disabled(busy)
                }
            } else { Button("Reveal answer", action: reveal).buttonStyle(RevioPrimaryButtonStyle()).disabled(busy) }
        }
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
        TextField("Your explanation", text: $answer, axis: .vertical).lineLimit(4...12).textFieldStyle(.roundedBorder)
    }
}
struct ExerciseFeedbackView: View {
    let attempt: ExerciseAttempt
    private var color: Color {
        if attempt.evaluation_method == "self_assessment" { return RevioDesign.Colors.neutral }
        if attempt.assessment == "partially_correct" { return RevioDesign.Colors.warning }
        return attempt.is_correct == true ? RevioDesign.Colors.success : RevioDesign.Colors.error
    }
    private var title: String {
        if attempt.evaluation_method == "self_assessment" { return "Self-assessment saved" }
        if attempt.assessment == "partially_correct" { return "Partially correct — keep building" }
        return attempt.is_correct == true ? "Correct — well done" : "Let's review this together"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            Text(title).font(.headline).foregroundStyle(color)
            Text(attempt.feedback)
            if let reference = attempt.correct_answer?.displayText { Text("Reference answer: \(reference)") }
            if let explanation = attempt.explanation, explanation != attempt.feedback { Text(explanation) }
            if let missing = attempt.missing_key_points, !missing.isEmpty { Text("To include: " + missing.joined(separator: "; ")) }
            if let misconceptions = attempt.misconceptions, !misconceptions.isEmpty { Text(misconceptions.joined(separator: "\n")) }
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(RevioDesign.Colors.surface, in: RoundedRectangle(cornerRadius: RevioDesign.Radius.input))
        .accessibilityElement(children: .combine)
    }
}
struct PracticeCompletionView: View {
    let result: SessionResult
    let done: () -> Void
    var body: some View {
        Text("Session complete").font(.title)
        Text("Total: \(result.total_exercises) · Answered: \(result.answered_exercises) · Skipped: \(result.skipped_exercises)")
        Text("Correct: \(result.correct_answers) · Partial: \(result.partially_correct_answers) · Incorrect: \(result.incorrect_answers)")
        if let accuracy = result.objective_accuracy_percentage {
            Text("Objective accuracy: \(accuracy.formatted(.number.precision(.fractionLength(0...2))))%")
        } else { Text("No objective accuracy is available for this session.") }
        if let score = result.average_objective_score { Text("Average objective score: \(score.formatted(.number.precision(.fractionLength(0...4))))") }
        Text("Session time: \(Duration.seconds(result.duration_seconds).formatted(.time(pattern: .minuteSecond)))")
        ForEach(FlashcardRating.allCases, id: \.self) { rating in
            if let count = result.flashcard_ratings[rating.rawValue], count > 0 { Text("\(rating.rawValue.capitalized): \(count) self-assessments") }
        }
        if let updates = result.recall_updates, !updates.isEmpty {
            Text("Future recalls have been automatically scheduled.")
            ForEach(updates) { update in
                VStack(alignment: .leading) { Text(update.concept_title); Text(update.next_review_at, format: .dateTime.month().day().hour().minute()).font(.subheadline) }
            }
        } else { Text("No recall dates changed in this session.") }
        Button("Return", action: done).buttonStyle(RevioPrimaryButtonStyle())
    }
}
