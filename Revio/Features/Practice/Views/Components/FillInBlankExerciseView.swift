import SwiftUI

struct FillInBlankExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isFocused: Bool
    @State private var draft = ""

    let sentence: String
    @Binding var answer: String
    /// Nil until the answer is graded.
    var isCorrect: Bool? = nil
    /// Ignores typing without disabling the field, which would close the keyboard and drop the buttons.
    var isLocked = false
    /// Puts the keyboard away while something covers the exercise.
    var isCovered = false
    /// Turns false once the next exercise needs no typing, so the keyboard leaves with this one.
    var keepsKeyboard: () -> Bool = { true }

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.section) {
            BlankSentenceText(sentence: sentence)

            TextField(
                "Missing word or phrase",
                text: $draft,
                prompt: Text("Missing word or phrase")
                    .foregroundStyle(ExerciseAnswerBox.neutralText(for: colorScheme)),
                axis: .vertical
            )
            .focused($isFocused)
            .modifier(ExerciseAnswerBox(border: border, fill: fill, isRight: isCorrect == true))
            .onTapGesture { isFocused = true }
            .accessibilityHint(isCorrect.map { $0 ? "Correct answer" : "Incorrect answer" } ?? "")
        }
        .onChange(of: answer, initial: true) { draft = answer }
        .onChange(of: draft) {
            if isLocked { draft = answer } else { answer = draft }
        }
        .onAppear {
            if !isLocked, !isCovered { isFocused = true }
        }
        .onChange(of: isCovered) { isFocused = !isCovered && !isLocked }
        .onChange(of: keepsKeyboard()) { _, keeps in
            if !keeps { isFocused = false }
        }
    }

    private var border: Color? {
        switch isCorrect {
        case true?: RevioDesign.Colors.correctAnswer
        case false?: RevioDesign.Colors.incorrectAnswerBorder
        case nil: isFocused ? RevioDesign.Colors.correctAnswer : nil
        }
    }

    private var fill: Color? {
        isCorrect.map { $0 ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerFill }
    }
}

/// The sentence with a line where the missing word goes. It is the title of its exercise.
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
