import SwiftUI

/// A text with several blanks that are typed, for exercises without words to choose from.
struct MultiBlankExerciseView: View {
    let segments: [String]
    /// One entry for each blank, empty until something is typed.
    @Binding var answer: [String]
    /// Whether each blank is right. Nil until the answer is graded.
    var results: [Bool]? = nil
    var isLocked = false
    var isCovered = false
    var keepsKeyboard: () -> Bool = { true }

    var body: some View {
        TypedBlanksView(segments: segments, answer: $answer, results: results, isLocked: isLocked,
                        isCovered: isCovered, keepsKeyboard: keepsKeyboard)
    }
}

#if DEBUG
#Preview("Multi Blank — Dark") { MultiBlankPreview().preferredColorScheme(.dark) }
#Preview("Multi Blank — Light") { MultiBlankPreview().preferredColorScheme(.light) }

private struct MultiBlankPreview: View {
    @State private var answer = ["", ""]
    @State private var isGraded = false

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.section) {
            ExerciseQuestionText(question: "Fill in every blank.")
            MultiBlankExerciseView(
                segments: ["Plants take in ", " through their leaves and ", " through their roots."],
                answer: $answer,
                results: isGraded ? zip(answer, ["carbon dioxide", "water"]).map { $0 == $1 } : nil,
                isLocked: isGraded
            )
            Spacer()
            Button(isGraded ? "Try again" : "Check") { isGraded.toggle() }
                .modifier(ExercisePrimaryActionStyle())
        }
        .padding()
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
    }
}
#endif
