import SwiftUI

/// The learner builds the missing word by tapping its pieces instead of typing it.
struct WordPiecesExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    /// Replaces the sentence, so its blank does not compete with the answer line. Nil if there is no real question.
    var question: String? = nil
    let sentence: String
    let pieces: [String]
    /// Empty when the pieces form one word, a space when they form a phrase.
    let separator: String
    /// The tapped pieces, in order.
    @Binding var answer: [String]
    /// Nil until the answer is graded.
    var isCorrect: Bool? = nil

    private let cornerRadius: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.large) {
            title
                // As far from its answer as every other title.
                .padding(.bottom, RevioDesign.Spacing.section - RevioDesign.Spacing.large)
            answerLine
            pieceBank
        }
    }

    @ViewBuilder private var title: some View {
        if let question {
            Text(question)
                .font(RevioDesign.Typography.authTitle)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        } else {
            BlankSentenceText(sentence: sentence)
        }
    }

    private var answerLine: some View {
        FlowLayout(spacing: 6, rowSpacing: 8, isCentered: false) {
            ForEach(Array(answer.enumerated()), id: \.element) { index, piece in
                tile(piece, color: resultColor)
                    // Each tile takes its colour as it starts to move.
                    .animation(.linear(duration: 0.03).delay(reaction(at: index)), value: isCorrect)
                    .modifier(AnswerReaction(isCorrect: isCorrect, delay: reaction(at: index),
                                             cornerRadius: cornerRadius, depth: RevioDesign.Size.buttonDepth))
                    .accessibilityHint("Removes this piece")
            }
        }
        // As tall as one tile, so the page does not move when the first piece arrives.
        .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.buttonMinHeight + RevioDesign.Size.buttonDepth,
               alignment: .topLeading)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) {
            Capsule()
                .fill(isCorrect == false ? RevioDesign.Colors.incorrectAnswerBorder
                      : ExerciseAnswerBox.neutralText(for: colorScheme))
                .frame(height: 2)
                .animation(.easeOut(duration: 0.15), value: isCorrect)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your answer")
        .accessibilityValue(answer.isEmpty ? "Empty" : answer.joined(separator: separator))
        .accessibilityHint(isCorrect.map { $0 ? "Correct answer" : "Incorrect answer" } ?? "")
    }

    /// Seconds until a tile reacts, so that they follow one another.
    private func reaction(at index: Int) -> Double {
        isCorrect == nil ? 0 : Double(index) * AnswerReaction.stagger
    }

    private var pieceBank: some View {
        FlowLayout(spacing: 10, rowSpacing: 10) {
            ForEach(pieces, id: \.self) { piece in
                ZStack {
                    // Holds the place of a used piece, so the others never move.
                    label(piece)
                        .hidden()
                        .background(Color(white: colorScheme == .dark ? 0.17 : 0.91),
                                    in: RoundedRectangle(cornerRadius: cornerRadius))
                        .padding(.bottom, RevioDesign.Size.buttonDepth)
                        .accessibilityHidden(true)

                    if !answer.contains(piece) {
                        tile(piece)
                            .accessibilityHint("Adds this piece to your answer")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func label(_ piece: String) -> some View {
        Text(piece)
            .font(RevioDesign.Typography.answer)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .frame(minHeight: RevioDesign.Size.buttonMinHeight)
    }

    /// The same tile in the bank and on the line, coloured once the answer is graded.
    private func tile(_ piece: String, color: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let background = RevioDesign.Colors.exerciseSessionBackground
        // Darker than the letters, so they stand out from the outline.
        let edge = color.map { colorScheme == .dark ? $0.mix(with: .black, by: 0.3) : $0 } ?? outline
        return Button { toggle(piece) } label: {
            label(piece)
                .foregroundStyle(color ?? .primary)
                .background(color.map { background.mix(with: $0, by: 0.1) } ?? background,
                            in: shape)
                .overlay { shape.strokeBorder(edge, lineWidth: 2) }
        }
        .buttonStyle(RevioRaisedContainerButtonStyle(
            cornerRadius: cornerRadius, depth: RevioDesign.Size.buttonDepth, edge: edge))
        .matchedGeometryEffect(id: piece, in: namespace, properties: .position)
    }

    private var outline: Color { Color(white: colorScheme == .dark ? 0.27 : 0.8) }

    private var resultColor: Color? {
        isCorrect.map { $0 ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerBorder }
    }

    private func toggle(_ piece: String) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.15)) {
            if let index = answer.firstIndex(of: piece) {
                answer.remove(at: index)
            } else {
                answer.append(piece)
            }
        }
    }
}

#if DEBUG
#Preview("Word Pieces — Check") {
    WordPiecesCheckPreview().preferredColorScheme(.dark)
}

private struct WordPiecesCheckPreview: View {
    @State private var answer = ["chlo", "ro", "phyll"]
    @State private var isCorrect: Bool?

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.section) {
            WordPiecesExerciseView(question: "What is the green pigment that captures light?",
                                   sentence: "The green pigment that captures light is {{blank}}.",
                                   pieces: ["phyll", "gen", "chlo", "plast", "ro"], separator: "",
                                   answer: $answer, isCorrect: isCorrect)
                .disabled(isCorrect != nil)
            Button(isCorrect == nil ? "Check" : "Try again") {
                isCorrect = isCorrect == nil ? answer == ["chlo", "ro", "phyll"] : nil
            }
            .modifier(ExercisePrimaryActionStyle())
        }
        .padding()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RevioDesign.Colors.exerciseSessionBackground)
    }
}

#Preview("Word Pieces — Dark") {
    WordPiecesPreview().preferredColorScheme(.dark)
}

#Preview("Word Pieces — Light") {
    WordPiecesPreview().preferredColorScheme(.light)
}

private struct WordPiecesPreview: View {
    @State private var word: [String] = []
    @State private var phrase = ["light"]
    private let sentence = "The green pigment that captures light is {{blank}}."
    private let pieces = ["phyll", "gen", "chlo", "plast", "ro"]

    var body: some View {
        ScrollView {
            VStack(spacing: RevioDesign.Spacing.section) {
                WordPiecesExerciseView(sentence: sentence, pieces: pieces, separator: "", answer: $word)
                WordPiecesExerciseView(sentence: "Plants absorb {{blank}}.", pieces: ["energy", "heat", "light"],
                                       separator: " ", answer: $phrase)
                WordPiecesExerciseView(sentence: sentence, pieces: pieces, separator: "",
                                       answer: .constant(["chlo", "ro", "phyll"]), isCorrect: true)
                    .disabled(true)
                WordPiecesExerciseView(sentence: sentence, pieces: pieces, separator: "",
                                       answer: .constant(["chlo", "ro", "plast"]), isCorrect: false)
                    .disabled(true)
            }
            .padding()
        }
        .background(RevioDesign.Colors.exerciseSessionBackground)
    }
}
#endif
