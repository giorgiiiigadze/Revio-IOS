import SwiftUI

/// The learner builds the missing word by tapping its pieces instead of typing it.
struct WordPiecesExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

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
            BlankSentenceText(sentence: sentence)
            answerLine
            pieceBank
        }
    }

    private var answerLine: some View {
        answerRows {
            ForEach(Array(answer.enumerated()), id: \.element) { index, piece in
                tile(piece, color: resultColor)
                    .animation(TileReaction.colorChange, value: isCorrect)
                    .modifier(TileReaction(isCorrect: isCorrect, delay: TileReaction.start + Double(index) * TileReaction.stagger))
                    .accessibilityHint("Removes this piece")
            }
        }
        .overlay {
            // Starts as the last tile lands, and shows only on the tiles.
            AnswerShine(isCorrect: isCorrect, delay: Double(answer.count - 1) * TileReaction.stagger + TileReaction.landing)
                .mask {
                    answerRows {
                        ForEach(answer, id: \.self) { piece in
                            label(piece)
                                .hidden()
                                .background(.black, in: RoundedRectangle(cornerRadius: cornerRadius))
                                .padding(.bottom, RevioDesign.Size.buttonDepth)
                        }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        // As tall as one tile, so the page does not move when the first piece arrives.
        .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.buttonMinHeight + RevioDesign.Size.buttonDepth,
               alignment: .topLeading)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) {
            Capsule()
                .fill(resultColor ?? ExerciseAnswerBox.neutralText(for: colorScheme))
                .frame(height: 2)
                .animation(TileReaction.colorChange, value: isCorrect)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your answer")
        .accessibilityValue(answer.isEmpty ? "Empty" : answer.joined(separator: separator))
        .accessibilityHint(isCorrect.map { $0 ? "Correct answer" : "Incorrect answer" } ?? "")
    }

    private func answerRows(@ViewBuilder content: () -> some View) -> some View {
        FlowLayout(spacing: 6, rowSpacing: 8, isCentered: false) { content() }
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
        let edge = color ?? outline
        return Button { toggle(piece) } label: {
            label(piece)
                .foregroundStyle(color ?? .primary)
                .background(RevioDesign.Colors.exerciseSessionBackground, in: shape)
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

/// Tiles hop one after another when the answer is right, like Rev, and shake together when it is wrong.
private struct TileReaction: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The grade's colour fades in as the first tile starts to move.
    static let colorChange = Animation.easeOut(duration: 0.15)
    /// Never zero: a keyframe without a duration has no valid value, and the first tile would vanish for a moment.
    static let start = 0.04
    /// Seconds between one tile's hop and the next.
    static let stagger = 0.08
    /// Seconds from the grade until the first tile is down again.
    static let landing = start + 0.38

    let isCorrect: Bool?
    let delay: Double

    nonisolated private struct Pose {
        var lift: CGFloat = 0
        var squash: CGFloat = 0
        var shift: CGFloat = 0
    }

    func body(content: Content) -> some View {
        // Zero keeps the tile still, also when the grade is cleared for the next exercise.
        let hop: CGFloat = isCorrect == true && !reduceMotion ? 1 : 0
        let shake: CGFloat = isCorrect == false && !reduceMotion ? 1 : 0

        content.keyframeAnimator(initialValue: Pose(), trigger: isCorrect) { tile, pose in
            tile
                .scaleEffect(x: 1 + 0.08 * pose.squash, y: 1 - 0.12 * pose.squash, anchor: .bottom)
                .offset(x: pose.shift, y: -pose.lift)
        } keyframes: { _ in
            KeyframeTrack(\.squash) {
                LinearKeyframe(0, duration: delay)
                CubicKeyframe(hop, duration: 0.1)
                CubicKeyframe(-0.6 * hop, duration: 0.1)
                CubicKeyframe(0, duration: 0.16)
                CubicKeyframe(0.7 * hop, duration: 0.08)
                CubicKeyframe(0, duration: 0.14)
            }
            KeyframeTrack(\.lift) {
                LinearKeyframe(0, duration: delay + 0.1)
                CubicKeyframe(16 * hop, duration: 0.14)
                CubicKeyframe(0, duration: 0.14)
            }
            KeyframeTrack(\.shift) {
                CubicKeyframe(-5 * shake, duration: 0.06)
                CubicKeyframe(5 * shake, duration: 0.09)
                CubicKeyframe(-3 * shake, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
        }
    }
}

/// One soft shine that crosses the finished word when it is right.
private struct AnswerShine: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isCorrect: Bool?
    let delay: Double

    var body: some View {
        // White would not show on the light tiles.
        let color = colorScheme == .dark ? Color.white.opacity(0.16) : RevioDesign.Colors.correctAnswer.opacity(0.18)
        // Zero keeps it out of sight before the word.
        let end: CGFloat = isCorrect == true && !reduceMotion ? 1 : 0
        // Far enough outside for the band to be fully hidden at both ends.
        let margin: CGFloat = 85

        GeometryReader { geometry in
            let size = geometry.size
            ShineBands(color: color, height: size.height * 3, widths: [48])
                .keyframeAnimator(initialValue: CGFloat(0), trigger: isCorrect) { bands, progress in
                    bands.position(x: -margin + (size.width + 2 * margin) * progress, y: size.height / 2)
                } keyframes: { _ in
                    MoveKeyframe(0)
                    LinearKeyframe(0, duration: max(delay, 0))
                    LinearKeyframe(end, duration: 0.38, timingCurve: .easeInOut)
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
            WordPiecesExerciseView(sentence: "The green pigment that captures light is {{blank}}.",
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
