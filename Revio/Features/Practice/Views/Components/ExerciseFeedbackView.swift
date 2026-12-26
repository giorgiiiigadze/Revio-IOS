import SwiftUI

struct ExerciseFeedbackView: View {
    @Environment(\.colorScheme) private var colorScheme

    static let appearanceAnimation = Animation.spring(duration: 0.25, bounce: 0.3)
    static let appearanceTransition = AnyTransition.asymmetric(
        insertion: .move(edge: .bottom),
        removal: .identity
    )

    let attempt: ExerciseAttempt
    let continueExercise: () -> Void

    @State private var showingDetails = false

    private var isSelfAssessment: Bool { attempt.evaluation_method == "self_assessment" }
    private var isPartial: Bool { attempt.assessment == "partially_correct" }
    private var isCorrect: Bool { attempt.is_correct == true && !isPartial && !isSelfAssessment }
    private var panelBackground: Color {
        if colorScheme == .dark {
            return isCorrect ? RevioDesign.Colors.correctAnswerBackground : Color(white: 56.0 / 255)
        }
        return isCorrect ? RevioDesign.Colors.correctAnswer.opacity(0.15) : Color(white: 0.94)
    }

    private var outcomeLabel: LocalizedStringKey {
        if isSelfAssessment { return "Self-assessment saved" }
        if isPartial { return "Partially correct" }
        return isCorrect ? "Correct answer" : "Incorrect answer"
    }

    var body: some View {
        HStack(spacing: 6) {
            if !isCorrect {
                Button("Why?") { showingDetails = true }
                    .buttonStyle(RevioPrimaryButtonStyle(face: Color(white: 0.89)))
                    .fixedSize(horizontal: true, vertical: false)
            }

            Button("Continue", action: continueExercise)
                .buttonStyle(RevioPrimaryButtonStyle(
                    face: isCorrect ? RevioDesign.Colors.correctAnswer : Color(white: 0.37),
                    edge: isCorrect ? RevioDesign.Colors.correctAnswerEdge : Color(white: 0.27),
                    foreground: isCorrect && colorScheme == .light ? .black : .white
                ))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(outcomeLabel))
        .padding(.horizontal)
        .padding(.top, RevioDesign.Spacing.medium)
        .padding(.bottom, RevioDesign.Spacing.small)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 14, topTrailingRadius: 14)
                .fill(panelBackground)
                .ignoresSafeArea(.container, edges: .bottom)
        }
        .sheet(isPresented: $showingDetails) {
            NavigationStack {
                ScrollView {
                    details
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .navigationTitle("Answer details")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingDetails = false }
                    }
                }
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            Text(attempt.feedback)
            if let reference = attempt.correct_answer?.displayText { Text("Reference answer: \(reference)") }
            if let explanation = attempt.explanation, explanation != attempt.feedback { Text(explanation) }
            if let missing = attempt.missing_key_points, !missing.isEmpty { Text("To include: " + missing.joined(separator: "; ")) }
            if let misconceptions = attempt.misconceptions, !misconceptions.isEmpty { Text(misconceptions.joined(separator: "\n")) }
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
        .padding(.bottom, RevioDesign.Spacing.small)
        .frame(maxWidth: .infinity)
        .background {
            shape
                .fill(Color("HomeStepSurface"))
                .ignoresSafeArea(edges: .bottom)
        }
        .accessibilityAddTraits(.isModal)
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

#Preview("Feedback Animation") {
    FeedbackAnimationPreview(attempt: sampleAttempt(isCorrect: true))
}

#Preview("Incorrect Feedback Animation") {
    FeedbackAnimationPreview(attempt: sampleAttempt(isCorrect: false))
}

private struct FeedbackAnimationPreview: View {
    let attempt: ExerciseAttempt
    @State private var isShowingFeedback = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button("Toggle feedback") {
            isShowingFeedback.toggle()
        }
        .buttonStyle(.borderedProminent)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if isShowingFeedback {
                    ExerciseFeedbackView(attempt: attempt) {
                        isShowingFeedback = false
                    }
                    .transition(ExerciseFeedbackView.appearanceTransition)
                }
            }
            .animation(reduceMotion || !isShowingFeedback ? nil : ExerciseFeedbackView.appearanceAnimation,
                       value: isShowingFeedback)
        }
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

#Preview("Correct Answer", traits: .sizeThatFitsLayout) {
    ExerciseFeedbackView(attempt: sampleAttempt(isCorrect: true), continueExercise: {})
        .frame(width: 390)
        .preferredColorScheme(.dark)
}

#Preview("Incorrect Answer", traits: .sizeThatFitsLayout) {
    ExerciseFeedbackView(attempt: sampleAttempt(isCorrect: false), continueExercise: {})
        .frame(width: 390)
        .preferredColorScheme(.dark)
}

private func sampleAttempt(isCorrect: Bool) -> ExerciseAttempt {
    ExerciseAttempt(
        attempt_id: UUID(), submission_id: UUID(), exercise_id: UUID(),
        submitted_answer: ["option_id": isCorrect ? "a" : "b"],
        evaluation_status: "completed", evaluation_method: "exact_match",
        is_correct: isCorrect, score: isCorrect ? 1 : 0,
        feedback: isCorrect ? "Pooling reduces spatial size." : "Pooling does not create training examples.",
        assessment: isCorrect ? "correct" : "incorrect",
        correct_answer: ReferenceAnswer(option_id: "a", text: "Reduces the spatial size of feature maps",
                                        accepted_answers: nil, reference_answer: nil, key_points: nil),
        explanation: nil, missing_key_points: nil, demonstrated_key_points: nil, misconceptions: nil,
        created_at: nil
    )
}
#endif
