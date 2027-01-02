import SwiftUI

/// Opened by "Why?": the feedback container grown to show a short reason.
struct AnswerExplanationPanel: View {
    @Environment(\.colorScheme) private var colorScheme

    let attempt: ExerciseAttempt
    /// False when the page already highlights the correct answer.
    let showsCorrectAnswer: Bool
    /// Returns to the feedback without moving on.
    let close: () -> Void
    let continueExercise: () -> Void

    private var reasons: [String] {
        let explanation = attempt.explanation == attempt.feedback ? nil : attempt.explanation
        return [attempt.feedback, explanation].compactMap { $0 }.filter { !$0.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.xLarge) {
            FeedbackHeader(message: FeedbackMessage(attempt: attempt, colorScheme: colorScheme))
                .accessibilityAddTraits(.isHeader)

            // As tall as its text, until that would push the button off the screen.
            ViewThatFits(in: .vertical) {
                details
                ScrollView { details }
            }

            Button("Got it", action: continueExercise)
                .modifier(ExercisePrimaryActionStyle(font: RevioDesign.Typography.authAction))
        }
        .modifier(FeedbackPanel(fill: FeedbackPanel.neutralFill(for: colorScheme)))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.large) {
            if showsCorrectAnswer, let correct = attempt.correct_answer?.displayText, !correct.isEmpty {
                section("Correct answer", [correct], color: RevioDesign.Colors.correctAnswer)
            }
            section(nil, reasons)
            section("What was missing", (attempt.missing_key_points ?? []).map { "• \($0)" })
            section("Watch out for", (attempt.misconceptions ?? []).map { "• \($0)" })
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The correct answer is bold and coloured; everything else is plain text.
    @ViewBuilder
    private func section(_ title: LocalizedStringKey?, _ lines: [String], color: Color? = nil) -> some View {
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: RevioDesign.Spacing.xSmall) {
                if let title {
                    Text(title)
                        .font(.custom("Sansation-Regular", size: 14, relativeTo: .footnote))
                        .foregroundStyle(ExerciseAnswerBox.neutralText(for: colorScheme))
                }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    text(line)
                        .font(color == nil ? RevioDesign.Typography.authPrompt : RevioDesign.Typography.authAction)
                        .foregroundStyle(color ?? .primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// Matching answers arrive as "left → right". Sansation has no arrow, so a thin one from another
    /// font would show; a symbol keeps the weight of the text around it.
    private func text(_ line: String) -> Text {
        let parts = line.components(separatedBy: "→")
        guard parts.count > 1 else { return Text(line) }
        let arrow = Text(Image(systemName: "arrow.right"))
            .font(.system(.footnote, weight: .heavy))
        return parts.dropFirst()
            .reduce(Text(parts[0])) { Text("\($0)\(arrow)\($1)") }
            .accessibilityLabel(Text(line.replacingOccurrences(of: " → ", with: ": ")))
    }
}

#if DEBUG
#Preview("Why Panel — Dark") {
    ExplanationPreview(attempt: .explanationSample).preferredColorScheme(.dark)
}

#Preview("Why Panel — Light") {
    ExplanationPreview(attempt: .explanationSample).preferredColorScheme(.light)
}

#Preview("Why Panel — Written Answer") {
    ExplanationPreview(attempt: .writtenExplanationSample, showsCorrectAnswer: true).preferredColorScheme(.dark)
}

#Preview("Why Panel — Matching") {
    ExplanationPreview(attempt: .matchingExplanationSample, showsCorrectAnswer: true).preferredColorScheme(.dark)
}

private struct ExplanationPreview: View {
    let attempt: ExerciseAttempt
    var showsCorrectAnswer = false

    var body: some View {
        ZStack(alignment: .bottom) {
            RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea()
            Color.black.opacity(0.4).ignoresSafeArea()
            AnswerExplanationPanel(attempt: attempt, showsCorrectAnswer: showsCorrectAnswer, close: {}, continueExercise: {})
        }
    }
}

private extension ExerciseAttempt {
    static let explanationSample = ExerciseAttempt(
        attempt_id: UUID(), submission_id: UUID(), exercise_id: UUID(), submitted_answer: ["option_id": "a"],
        evaluation_status: "completed", evaluation_method: "exact_match", is_correct: false, score: 0,
        feedback: "Plants use carbon dioxide to make sugars during photosynthesis.", assessment: "incorrect",
        correct_answer: ReferenceAnswer(option_id: "b", text: "Carbon dioxide", accepted_answers: nil,
                                        reference_answer: nil, key_points: nil),
        explanation: nil, missing_key_points: nil, demonstrated_key_points: nil, misconceptions: nil, created_at: nil
    )

    static let matchingExplanationSample = ExerciseAttempt(
        attempt_id: UUID(), submission_id: UUID(), exercise_id: UUID(), submitted_answer: [:],
        evaluation_status: "completed", evaluation_method: "exact_match", is_correct: false, score: 0.33,
        feedback: "Enzymes work best at one temperature.", assessment: "partially_correct",
        correct_answer: ReferenceAnswer(
            option_id: nil,
            text: "High temperature → Increases enzyme activity\nLow temperature → Decreases enzyme activity\nOptimal temperature → Maintains maximum efficiency",
            accepted_answers: nil, reference_answer: nil, key_points: nil),
        explanation: nil, missing_key_points: nil, demonstrated_key_points: nil, misconceptions: nil, created_at: nil
    )

    static let writtenExplanationSample = ExerciseAttempt(
        attempt_id: UUID(), submission_id: UUID(), exercise_id: UUID(),
        submitted_answer: ["text": "Plants turn light into sugar."],
        evaluation_status: "completed", evaluation_method: "ai", is_correct: false, score: 0.5,
        feedback: "You have the main idea, but not everything the plant takes in and gives off.",
        assessment: "partially_correct",
        correct_answer: ReferenceAnswer(
            option_id: nil, text: nil, accepted_answers: nil,
            reference_answer: "Plants use light, water and carbon dioxide to make sugar, and release oxygen.", key_points: nil),
        explanation: nil, missing_key_points: ["Water and carbon dioxide are used", "Oxygen is released"],
        demonstrated_key_points: nil, misconceptions: nil, created_at: nil
    )
}
#endif
