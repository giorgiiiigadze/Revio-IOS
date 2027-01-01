import SwiftUI

/// A text with several blanks, filled by tapping words below it.
struct WordTilesExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace
    @ScaledMetric(relativeTo: .body) private var blankWidth: CGFloat = 80
    @ScaledMetric(relativeTo: .body) private var wordSpacing: CGFloat = 5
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
        VStack(spacing: RevioDesign.Spacing.large) {
            passage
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
        FlowLayout(spacing: wordSpacing, rowSpacing: 8, isCentered: false) {
            ForEach(Array(BlankPassage.units(segments).enumerated()), id: \.offset) { _, unit in
                HStack(spacing: 0) {
                    ForEach(Array(unit.enumerated()), id: \.offset) { _, part in
                        switch part {
                        case .text(let text):
                            Text(text)
                                .font(RevioDesign.Typography.exercisePassage)
                                .accessibilityHidden(true)
                        case .blank(let index):
                            blank(index)
                        }
                    }
                }
                // Every line is as tall as a tile, so filling a blank does not move the lines.
                .frame(minHeight: RevioDesign.Size.controlMinHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // Reads the text as a whole instead of word by word.
            Color.clear
                .accessibilityElement()
                .accessibilityLabel(segments.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " blank "))
                .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func blank(_ index: Int) -> some View {
        let word = answer.indices.contains(index) ? answer[index] : ""
        if word.isEmpty {
            let isActive = active == index
            Button { chosen = index } label: {
                Color.clear
                    .frame(width: blankWidth, height: RevioDesign.Size.controlMinHeight)
                    .overlay(alignment: .bottom) {
                        Capsule()
                            .fill(isActive ? RevioDesign.Colors.correctAnswer : ExerciseAnswerBox.neutralText(for: colorScheme))
                            .frame(height: 2)
                            .padding(.bottom, 7)
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .animation(.easeOut(duration: 0.15), value: isActive)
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
                .modifier(AnswerReaction(isCorrect: isRight, delay: delay, cornerRadius: WordTile.cornerRadius,
                                         depth: RevioDesign.Size.buttonDepth))
                .matchedGeometryEffect(id: word, in: namespace, properties: .position)
                .accessibilityValue(accessibilityValue(of: index, isRight: isRight))
                .accessibilityHint(isEnabled ? "Removes this word" : "")
        }
    }

    private var wordBank: some View {
        FlowLayout(spacing: 10, rowSpacing: 10) {
            ForEach(words.filter { !answer.contains($0) }, id: \.self) { word in
                WordTile(text: word, size: .inline) { place(word) }
                    .matchedGeometryEffect(id: word, in: namespace, properties: .position)
                    .accessibilityHint(active.map { "Puts this word in blank \($0 + 1)" } ?? "")
            }
        }
        .frame(maxWidth: .infinity)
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
