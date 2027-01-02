import SwiftUI

/// A sentence with one blank that is typed in place.
struct FillInBlankExerciseView: View {
    /// Shown above the sentence. Nil if there is no real question.
    var question: String? = nil
    let sentence: String
    @Binding var answer: String
    /// Nil until the answer is graded.
    var isCorrect: Bool? = nil
    var isLocked = false
    var isCovered = false
    var keepsKeyboard: () -> Bool = { true }

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.section) {
            ExerciseQuestionText(question: question ?? String(localized: "Fill in the blank."))

            TypedBlanksView(
                segments: sentence.components(separatedBy: "{{blank}}"),
                answer: Binding(get: { [answer] }, set: { answer = $0.first ?? "" }),
                results: isCorrect.map { [$0] },
                isLocked: isLocked,
                isCovered: isCovered,
                keepsKeyboard: keepsKeyboard
            )
        }
    }
}

/// The sentence with a line where the missing word goes, as the title of a word pieces exercise.
struct BlankSentenceText: View {
    @Environment(\.colorScheme) private var colorScheme

    let sentence: String

    var body: some View {
        let parts = sentence.components(separatedBy: "{{blank}}")
        // Underlined invisible letters draw one solid line. Spaces would lose it at the start of a line.
        let blank = Text("nnnnnn")
            .foregroundStyle(.clear)
            .underline(color: ExerciseAnswerBox.neutralText(for: colorScheme))
        Text("\(Text(parts[0]))\(blank)\(Text(parts.dropFirst().joined() + ExerciseQuestionText.lineFiller))")
            .font(RevioDesign.Typography.exerciseQuestion)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(sentence.replacingOccurrences(of: "{{blank}}", with: "blank"))
            .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
#Preview("Fill in Blank — Dark") {
    FillInBlankPreview().preferredColorScheme(.dark)
}

#Preview("Fill in Blank — Light") {
    FillInBlankPreview().preferredColorScheme(.light)
}

private struct FillInBlankPreview: View {
    @State private var answer = ""
    private let sentence = "The green pigment that captures light is {{blank}}."

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.section) {
            FillInBlankExerciseView(sentence: sentence, answer: $answer)
            FillInBlankExerciseView(sentence: sentence, answer: .constant("chlorophyll"), isCorrect: true, isLocked: true)
            FillInBlankExerciseView(sentence: sentence, answer: .constant("water"), isCorrect: false, isLocked: true)
        }
        .padding()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RevioDesign.Colors.exerciseSessionBackground)
    }
}
#endif
