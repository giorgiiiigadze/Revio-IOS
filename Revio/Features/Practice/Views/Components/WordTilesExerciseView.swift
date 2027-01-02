import SwiftUI

/// A text with several blanks, filled by tapping words below it.
struct WordTilesExerciseView: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace
    @ScaledMetric(relativeTo: .body) private var blankWidth: CGFloat = 80
    /// The blank the learner chose to fill next.
    @State private var chosen: Int?

    /// The text before, between and after the blanks.
    let segments: [String]
    let words: [String]
    /// One entry for each blank, empty until it is filled.
    @Binding var answer: [String]
    /// Whether each blank is right. Nil until the answer is graded.
    var results: [Bool]? = nil

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.xxLarge) {
            passage
                // A tapped word moves in front of the container.
                .zIndex(1)
            wordBank
        }
    }

    /// The blank that the next word goes to.
    private var active: Int? {
        guard isEnabled else { return nil }
        if let chosen, answer.indices.contains(chosen), answer[chosen].isEmpty { return chosen }
        return BlankPassage.nextEmpty(after: -1, in: answer)
    }

    private var passage: some View {
        BlankPassageView(segments: segments) { blank($0) }
    }

    @ViewBuilder private func blank(_ index: Int) -> some View {
        let word = answer.indices.contains(index) ? answer[index] : ""
        if word.isEmpty {
            let isActive = active == index
            Button { chosen = index } label: {
                Color.clear
                    .frame(width: blankWidth, height: RevioDesign.Size.controlMinHeight)
                    .overlay(alignment: .bottom) {
                        BlankLine(isActive: isActive)
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Blank \(index + 1)")
            .accessibilityValue("Empty")
            .accessibilityAddTraits(isActive ? .isSelected : [])
        } else {
            let isRight = results.flatMap { $0.indices.contains(index) ? $0[index] : nil }
            let delay = isRight == nil ? 0 : Double(index) * AnswerReaction.stagger
            WordTile(text: word, color: isRight.map {
                $0 ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerBorder
            }, size: .inline) { remove(from: index) }
                // Each tile takes its colour as it starts to move.
                .animation(.linear(duration: 0.03).delay(delay), value: isRight)
                .modifier(AnswerReaction(isCorrect: isRight, delay: delay, cornerRadius: WordTile.cornerRadius))
                .matchedGeometryEffect(id: word, in: namespace, properties: .position)
                .accessibilityValue(accessibilityValue(of: index, isRight: isRight))
                .accessibilityHint(isEnabled ? "Removes this word" : "")
        }
    }

    private var wordBank: some View {
        FlowLayout() {
            ForEach(words, id: \.self) { word in
                ZStack {
                    WordTileSlot(text: word, size: .inline)

                    if !answer.contains(word) {
                        WordTile(text: word, size: .inline) { place(word) }
                            .matchedGeometryEffect(id: word, in: namespace, properties: .position)
                            .accessibilityHint(active.map { "Puts this word in blank \($0 + 1)" } ?? "")
                    }
                }
            }
        }
        .modifier(WordTileContainer())
    }

    private var moveAnimation: Animation? { reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.15) }

    private func place(_ word: String) {
        // The second of two quick taps must not use the word twice.
        guard let active, !answer.contains(word) else { return }
        withAnimation(moveAnimation) {
            answer[active] = word
            chosen = BlankPassage.nextEmpty(after: active, in: answer)
        }
    }

    private func remove(from index: Int) {
        withAnimation(moveAnimation) {
            answer[index] = ""
            chosen = index
        }
    }

    private func accessibilityValue(of index: Int, isRight: Bool?) -> Text {
        switch isRight {
        case nil: Text("Blank \(index + 1)")
        case true?: Text("Blank \(index + 1), correct")
        case false?: Text("Blank \(index + 1), incorrect")
        }
    }
}

#if DEBUG
#Preview("Word Tiles — Dark") { WordTilesPreview().preferredColorScheme(.dark) }
#Preview("Word Tiles — Light") { WordTilesPreview().preferredColorScheme(.light) }

private struct WordTilesPreview: View {
    @State private var answer = ["mixed", "", ""]
    @State private var isGraded = false

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.section) {
            ExerciseQuestionText(question: "Fill in every blank.")
            WordTilesExerciseView(
                segments: ["Gini impurity measures how ", " a node is. A pure node has a value of ",
                           ", and a good split makes the impurity ", "."],
                words: ["lower", "one", "mixed", "zero", "higher"],
                answer: $answer,
                results: isGraded ? zip(answer, ["mixed", "zero", "lower"]).map { $0 == $1 } : nil
            )
            .disabled(isGraded)
            Spacer()
            Button(isGraded ? "Try again" : "Check") { isGraded.toggle() }
                .modifier(ExercisePrimaryActionStyle())
                .disabled(answer.contains(""))
        }
        .padding()
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
    }
}
#endif
