import SwiftUI

struct ExerciseFeedbackView: View {
    @Environment(\.colorScheme) private var colorScheme

    static let appearanceAnimation = Animation.spring(duration: 0.25, bounce: 0.3)
    static let appearanceTransition = AnyTransition.asymmetric(
        insertion: .move(edge: .bottom),
        removal: .identity
    )

    let attempt: ExerciseAttempt
    /// The question was answered wrong before.
    var isRedo = false
    /// The answer is still being saved after Continue was tapped.
    var isContinuing = false
    /// What a correct bonus answer earned in total. Nil for every other answer.
    var bonusXP: Int?
    var bonusCoinHasLeft = false
    var bonusCoinLeft: (CGRect) -> Void = { _ in }
    var explain: () -> Void = {}
    let continueExercise: () -> Void

    /// Rating a flashcard is never a mistake, and its answer is already on screen.
    private var isPositive: Bool { attempt.isFullyCorrect || attempt.isSelfAssessment }
    private var panelBackground: Color {
        guard isPositive else { return FeedbackPanel.neutralFill(for: colorScheme) }
        return colorScheme == .dark ? RevioDesign.Colors.correctAnswerBackground
            : RevioDesign.Colors.correctAnswer.opacity(0.15)
    }

    private var outcomeLabel: LocalizedStringKey {
        if attempt.isSelfAssessment { return "Self-assessment saved" }
        if attempt.isPartial { return "Partially correct" }
        return attempt.isFullyCorrect ? "Correct answer" : "Incorrect answer"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FeedbackPanel.spacing) {
            HStack(spacing: RevioDesign.Spacing.small) {
                FeedbackHeader(message: FeedbackMessage(attempt: attempt, colorScheme: colorScheme, isRedo: isRedo))
                if let bonusXP {
                    Spacer(minLength: 0)
                    // Taller than the header, but must not make the panel taller.
                    BonusXPReward(amount: bonusXP, coinHasLeft: bonusCoinHasLeft, coinLeft: bonusCoinLeft)
                        .padding(.vertical, -RevioDesign.Spacing.xSmall)
                }
            }

            HStack(spacing: RevioDesign.Spacing.small) {
                if isPositive {
                    continueButton(tint: colorScheme == .light ? .black : .white)
                        .buttonStyle(RevioPrimaryButtonStyle(
                            face: RevioDesign.Colors.correctAnswer,
                            edge: RevioDesign.Colors.correctAnswerEdge,
                            foreground: colorScheme == .light ? .black : .white
                        ))
                } else {
                    Button("Why?", action: explain)
                        .buttonStyle(RevioPrimaryButtonStyle(face: Color(white: 0.89)))
                        .fixedSize(horizontal: true, vertical: false)

                    continueButton(tint: .white)
                        .buttonStyle(FeedbackPanel.neutralButtonStyle)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(outcomeLabel))
        .modifier(FeedbackPanel(fill: panelBackground))
    }

    private func continueButton(tint: Color) -> some View {
        Button(action: continueExercise) {
            BusyLabel(title: "Continue", isBusy: isContinuing, busyDescription: "Saving", tint: tint)
        }
    }
}

/// The bottom container shared by the feedback and its "Why?" explanation.
struct FeedbackPanel: ViewModifier {
    let fill: Color

    /// Used above the header and between it and the buttons, so the two gaps match.
    static let spacing = RevioDesign.Spacing.xLarge

    static let neutralButtonStyle = RevioPrimaryButtonStyle(
        face: Color(white: 0.37), edge: Color(white: 0.27), foreground: .white
    )

    static func neutralFill(for colorScheme: ColorScheme) -> Color {
        Color(white: colorScheme == .dark ? 56.0 / 255 : 0.94)
    }

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, RevioDesign.Spacing.large)
            .padding(.top, Self.spacing)
            .padding(.bottom, RevioDesign.Spacing.small)
            .frame(maxWidth: .infinity)
            .background {
                UnevenRoundedRectangle(topLeadingRadius: RevioDesign.Radius.large, topTrailingRadius: RevioDesign.Radius.large)
                    .fill(fill)
                    // Also continues behind the keyboard's rounded corners.
                    .ignoresSafeArea(edges: .bottom)
            }
    }
}

extension ExerciseAttempt {
    var isSelfAssessment: Bool { evaluation_method == "self_assessment" }
    var isPartial: Bool { assessment == "partially_correct" }
    var isFullyCorrect: Bool { is_correct == true && !isPartial && !isSelfAssessment }
}

struct FeedbackMessage {
    let text: LocalizedStringKey
    let symbol: String
    let color: Color

    init(attempt: ExerciseAttempt, colorScheme: ColorScheme, isRedo: Bool = false) {
        if attempt.isSelfAssessment {
            text = "Saved for next time"
            symbol = "checkmark"
            color = RevioDesign.Colors.correctAnswer
        } else if attempt.isPartial {
            text = "Almost there!"
            symbol = "ellipsis"
            color = RevioDesign.Colors.partialAnswer(for: colorScheme)
        } else if attempt.isFullyCorrect {
            // Varies between answers but stays the same whenever this one is shown again.
            let praise: [LocalizedStringKey] = ["Nicely done!", "You got it!", "Nailed it!", "Well remembered!"]
            text = isRedo ? "Mistake fixed!" : praise[Int(attempt.id.uuid.15) % praise.count]
            symbol = "checkmark"
            color = RevioDesign.Colors.correctAnswer
        } else {
            text = "Not quite"
            symbol = "xmark"
            color = colorScheme == .dark ? RevioDesign.Colors.incorrectAnswerBorder : RevioDesign.Colors.incorrectAnswerFill
        }
    }
}

/// The outcome in words, beside its icon.
struct FeedbackHeader: View {
    let message: FeedbackMessage

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            Image(systemName: message.symbol)
                .font(.system(size: 12, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(message.color, in: Circle())
                .accessibilityHidden(true)

            Text(message.text)
                .font(.custom("Sansation-Bold", size: 22, relativeTo: .title3))
                .foregroundStyle(message.color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct PracticeExitConfirmation: View {
    @Environment(\.colorScheme) private var colorScheme

    let keepGoing: () -> Void
    let quit: () -> Void

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: RevioDesign.Radius.large, topTrailingRadius: RevioDesign.Radius.large)

        VStack(spacing: RevioDesign.Spacing.large) {
            Text("Are you sure you want to leave?\nUnsubmitted answers may be lost.")
                .font(RevioDesign.Typography.authAction)
                .multilineTextAlignment(.center)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: RevioDesign.Spacing.small) {
                Button("Keep Going", action: keepGoing)
                    .modifier(ExercisePrimaryActionStyle())

                Button("Quit Now", role: .destructive, action: quit)
                    .font(RevioDesign.Typography.authAction)
                    .foregroundStyle(RevioDesign.Colors.incorrectAnswerBorder)
                    .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.controlMinHeight)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, RevioDesign.Spacing.large)
        .padding(.top, RevioDesign.Spacing.xxLarge)
        .padding(.bottom, RevioDesign.Spacing.small)
        .frame(maxWidth: .infinity)
        .background {
            shape
                .fill(colorScheme == .dark ? Color("HomeStepSurface") : .white)
                .ignoresSafeArea(edges: .bottom)
        }
        .accessibilityAddTraits(.isModal)
    }
}

#if DEBUG
#Preview("Practice Exit Confirmation — Light", traits: .sizeThatFitsLayout) {
    PracticeExitConfirmation(keepGoing: {}, quit: {})
        .frame(width: 390)
        .padding(.top, RevioDesign.Spacing.xLarge)
        .background(Color(white: 0.6))
        .preferredColorScheme(.light)
}

#Preview("Practice Exit Confirmation", traits: .sizeThatFitsLayout) {
    PracticeExitConfirmation(keepGoing: {}, quit: {})
        .frame(width: 390)
        .padding(.top, RevioDesign.Spacing.xLarge)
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
        .padding(RevioDesign.Spacing.xLarge)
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

#Preview("Correct Answer — Light", traits: .sizeThatFitsLayout) {
    ExerciseFeedbackView(attempt: sampleAttempt(isCorrect: true), continueExercise: {})
        .frame(width: 390)
        .preferredColorScheme(.light)
}

#Preview("Bonus Answer", traits: .sizeThatFitsLayout) {
    ExerciseFeedbackView(attempt: sampleAttempt(isCorrect: true), bonusXP: 3, continueExercise: {})
        .frame(width: 390)
        .preferredColorScheme(.dark)
}

#Preview("Bonus Answer — Light", traits: .sizeThatFitsLayout) {
    ExerciseFeedbackView(attempt: sampleAttempt(isCorrect: true), bonusXP: 3, continueExercise: {})
        .frame(width: 390)
        .preferredColorScheme(.light)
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
