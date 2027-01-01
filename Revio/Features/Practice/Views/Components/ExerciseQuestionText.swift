import SwiftUI

/// The question at the top of an exercise. Every line is filled before the text wraps.
struct ExerciseQuestionText: View {
    /// iOS wraps a line early so that a short last word is not left alone. Invisible characters of no width
    /// make that word count as a long one, which leaves the earlier lines full.
    static let lineFiller = String(repeating: "\u{2060}", count: 20)

    let question: String

    var body: some View {
        Text(question + Self.lineFiller)
            .font(RevioDesign.Typography.exerciseQuestion)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(question)
            .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
#Preview("Question Wrapping") {
    VStack(spacing: RevioDesign.Spacing.section) {
        ExerciseQuestionText(question: "What is the green pigment that captures light?")
        ExerciseQuestionText(question: "Which gas do plants take in?")
        ExerciseQuestionText(question: "During photosynthesis, which substances does a plant take in from the air and the soil to make its own sugar?")
    }
    .padding()
    .frame(maxHeight: .infinity, alignment: .top)
    .background(RevioDesign.Colors.exerciseSessionBackground)
    .preferredColorScheme(.dark)
}
#endif
