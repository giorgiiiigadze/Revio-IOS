import SwiftUI

struct PracticeSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: PracticeSessionModel
    @State private var confirmingAbandon = false
    @State private var confirmingExit = false
    private var restartPreview: (() -> Void)?

    init(auth: AuthService, target: PracticeTarget, restartPreview: (() -> Void)? = nil) {
        _model = State(initialValue: PracticeSessionModel(auth: auth, launch: .practice(target)))
        self.restartPreview = restartPreview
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
    private var showsSessionOptions: Bool {
        if case .resume = model.launch { return false }
        return model.session != nil && !model.isCompleted && !model.isAbandoned
    }

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            if let result = model.result, model.isCompleted {
                PracticeCompletionView(result: result) { dismiss() }
            } else if model.isAbandoned {
                Text("This session was ended. Your recorded answers are saved.")
                Button("Return") { dismiss() }
            } else {
                if let exercise = model.current {
                    if isMultipleChoice {
                        Text(exercise.question)
                            .font(RevioDesign.Typography.authTitle)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 0)
                        exerciseContent(exercise)
                            .offset(y: -RevioDesign.Spacing.medium)
                        Spacer(minLength: 0)
                    } else {
                        ExercisePromptView(type: exercise.exercise_type, question: exercise.question)
                        exerciseContent(exercise)
                        if isFlashcard, model.feedback == nil {
                            ExerciseActionsView(model: model, isFlashcard: true)
                        }
                    }
                } else if model.readyToComplete {
                    Text("All exercises are resolved. Finish to save your results and schedule recalls.")
                    Button("Finish session") { Task { await model.finish() } }
                        .modifier(ExercisePrimaryActionStyle())
                } else if model.session == nil && !model.isLoading {
                    Button("Open or recover session") { Task { await model.load() } }
                }
                if let error = model.error {
                    Text(error).foregroundStyle(RevioDesign.Colors.error)
                    if model.session != nil { Button("Refresh saved session") { Task { await model.recover() } } }
                }
                if model.isLoading { ProgressView("Saving or retrieving learning progress…") }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .disabled(model.isLoading)
        .safeAreaInset(edge: .top, spacing: 0) {
            ExerciseSessionHeader(
                progress: headerProgress,
                canClose: !model.isLoading,
                showsSessionOptions: showsSessionOptions,
                canEndSession: !model.isLoading && !model.pending,
                closeLabel: restartPreview == nil ? "Close practice session" : "Restart preview",
                close: {
                    if model.isCompleted || model.isAbandoned {
                        dismiss()
                    } else {
                        confirmingExit = true
                    }
                },
                endSession: { confirmingAbandon = true }
            )
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if let feedback = model.feedback, !model.isCompleted, !model.isAbandoned {
                    ExerciseFeedbackView(attempt: feedback) {
                        model.continueAfterFeedback()
                    }
                    .id(feedback.id)
                    .transition(ExerciseFeedbackView.appearanceTransition)
                } else if model.current != nil, !isFlashcard, !model.isCompleted, !model.isAbandoned {
                    VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
                        ExerciseActionsView(model: model, isFlashcard: false)
                    }
                    .padding(.horizontal)
                    .padding(.top, RevioDesign.Spacing.medium)
                    .padding(.bottom, RevioDesign.Spacing.small)
                    .transition(.identity)
                }
            }
            .disabled(model.isLoading)
            .animation(reduceMotion || model.feedback == nil ? nil : ExerciseFeedbackView.appearanceAnimation,
                       value: model.feedback?.id)
        }
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
        .allowsHitTesting(!confirmingExit)
        .accessibilityHidden(confirmingExit)
        .overlay {
            ZStack(alignment: .bottom) {
                if confirmingExit {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                        .onTapGesture { confirmingExit = false }
                        .accessibilityHidden(true)
                        .transition(.opacity)

                    PracticeExitConfirmation(
                        keepGoing: { confirmingExit = false },
                        quit: {
                            confirmingExit = false
                            if let restartPreview { restartPreview() } else { dismiss() }
                        }
                    )
                    .transition(ExerciseFeedbackView.appearanceTransition)
                }
            }
            .allowsHitTesting(confirmingExit)
        }
        .animation(reduceMotion || !confirmingExit ? nil : ExerciseFeedbackView.appearanceAnimation,
                   value: confirmingExit)
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar, .tabBar)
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

    private var isMultipleChoice: Bool {
        if case .multipleChoice? = model.current?.content { return true }
        return false
    }

    private var isFlashcard: Bool {
        model.current?.exercise_type == "flashcard"
    }

    private var headerProgress: ExerciseProgressView? {
        guard model.current != nil, !model.isCompleted, !model.isAbandoned else { return nil }
        return ExerciseProgressView(
            progress: model.progress,
            currentNumber: model.index + 1,
            totalCount: model.exercises.count
        )
    }

    @ViewBuilder private func exerciseContent(_ exercise: Exercise) -> some View {
        @Bindable var model = model
        switch exercise.content {
        case .multipleChoice(let options):
            MultipleChoiceExerciseView(
                options: options,
                answer: $model.answer,
                correctOption: model.feedback?.correct_answer?.option_id,
                isIncorrect: model.feedback?.is_correct == false
            )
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

struct PracticeExitConfirmation: View {
    let keepGoing: () -> Void
    let quit: () -> Void

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)

        VStack(spacing: 16) {
            Text("Are you sure you want to leave?\nUnsubmitted answers may be lost.")
                .font(RevioDesign.Typography.authAction)
                .multilineTextAlignment(.center)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 8) {
                Button("Keep Going", action: keepGoing)
                    .buttonStyle(RevioPrimaryButtonStyle())

                Button("Quit Now", role: .destructive, action: quit)
                    .font(RevioDesign.Typography.authAction)
                    .foregroundStyle(RevioDesign.Colors.incorrectAnswerBorder)
                    .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.controlMinHeight)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background {
            shape
                .fill(Color("HomeStepSurface"))
                .ignoresSafeArea(edges: .bottom)
        }
        .accessibilityAddTraits(.isModal)
    }
}

private struct ExerciseSessionHeader: View {
    let progress: ExerciseProgressView?
    let canClose: Bool
    let showsSessionOptions: Bool
    let canEndSession: Bool
    let closeLabel: LocalizedStringKey
    let close: () -> Void
    let endSession: () -> Void

    private let buttonSize = RevioDesign.Size.controlMinHeight
    private let closeIconSize: CGFloat = 16

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.medium) {
            if let progress {
                progress
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .padding(.leading, closeIconSize + RevioDesign.Spacing.medium)
            } else {
                Spacer(minLength: 0)
            }

            if showsSessionOptions {
                Menu {
                    Button("End session", role: .destructive, action: endSession)
                        .disabled(!canEndSession)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: buttonSize, height: buttonSize)
                        .contentShape(Circle())
                        .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Session options")
            }
        }
        .frame(minHeight: buttonSize)
        .overlay(alignment: .leading) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: closeIconSize, weight: .semibold))
                    .foregroundStyle(RevioDesign.Colors.textSecondary)
                    .frame(width: buttonSize, height: buttonSize, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(RevioPlainButtonStyle())
            .accessibilityLabel(Text(closeLabel))
            .accessibilitySortPriority(1)
            .disabled(!canClose)
        }
        .padding(.horizontal)
        .padding(.vertical, 4)
        .background(RevioDesign.Colors.exerciseSessionBackground)
    }
}

#if DEBUG
#Preview("Practice Exit Confirmation", traits: .sizeThatFitsLayout) {
    PracticeExitConfirmation(keepGoing: {}, quit: {})
        .frame(width: 390)
        .padding(.top, 20)
        .background(RevioDesign.Colors.exerciseSessionBackground)
        .preferredColorScheme(.dark)
}

private extension PracticeSessionView {
    init(previewSession: PracticeSession) {
        let model = PracticeSessionModel(previewSession: previewSession)
        model.answer = "b"
        _model = State(initialValue: model)
    }
}

#Preview("Exercise Page") {
    let sample = Data("""
        {
            "id": "00000000-0000-0000-0000-000000000001",
            "scope_type": "concept",
            "session_type": "practice",
            "status": "in_progress",
            "total_exercises": 2,
            "answered_exercises": 0,
            "skipped_exercises": 1,
            "exercises": [
                {
                    "id": "00000000-0000-0000-0000-000000000002",
                    "concept_id": "00000000-0000-0000-0000-000000000004",
                    "position": 0,
                    "exercise_type": "flashcard",
                    "question": "What is a convolutional neural network?",
                    "difficulty": "easy",
                    "skipped_at": "2026-12-11T09:00:00Z",
                    "content": {}
                },
                {
                    "id": "00000000-0000-0000-0000-000000000003",
                    "concept_id": "00000000-0000-0000-0000-000000000004",
                    "position": 1,
                    "exercise_type": "multiple_choice",
                    "question": "What is the derivative of sin(x)?",
                    "difficulty": "easy",
                    "content": {
                        "options": [
                            { "id": "a", "text": "cos(x)" },
                            { "id": "b", "text": "-cos(x)" },
                            { "id": "c", "text": "-sin(x)" },
                            { "id": "d", "text": "tan(x)" }
                        ]
                    }
                }
            ]
        }
        """.utf8)

    if let session = try? LearningJSON.decoder().decode(PracticeSession.self, from: sample) {
        NavigationStack {
            PracticeSessionView(previewSession: session)
        }
        .preferredColorScheme(.dark)
    } else {
        Text("The exercise preview data could not be loaded.")
    }
}
#endif
