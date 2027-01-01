import SwiftUI

/// A grid of big tiles. More than one can be picked.
struct SelectAllExerciseView: View {
    /// Seconds between one right answer's jump and the next. Longer than for word tiles, to suit the larger ones.
    private static let stagger = 0.08
    private static let columns = 2

    let options: [ExerciseOption]
    @Binding var answer: [String]
    /// Nil until the answer is graded.
    var correctOptions: [String]? = nil

    var body: some View {
        let marks = options.map { OptionMark($0.id, picked: answer, correct: correctOptions) }

        VStack(spacing: 12) {
            ForEach(Array(stride(from: 0, to: options.count, by: Self.columns)), id: \.self) { start in
                HStack(spacing: 12) {
                    ForEach(start..<min(start + Self.columns, options.count), id: \.self) { index in
                        // Only the right answers wait for each other, in reading order.
                        let turn = marks[index] == .right ? marks[..<index].count { $0 == .right } : 0
                        OptionTile(text: options[index].text, mark: marks[index], delay: Double(turn) * Self.stagger) {
                            toggle(options[index].id)
                        }
                    }
                }
                // Both tiles of a row are as tall as the longer text needs.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func toggle(_ id: String) {
        if let index = answer.firstIndex(of: id) {
            answer.remove(at: index)
        } else {
            answer.append(id)
        }
    }
}

private struct OptionTile: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var cornerSize: CGFloat = 30

    private static let cornerRadius = ExerciseAnswerBox.cornerRadius

    let text: String
    let mark: OptionMark
    let delay: Double
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)

        Button(action: action) {
            Text(text)
                .font(RevioDesign.Typography.answer)
                .multilineTextAlignment(.center)
                .foregroundStyle(mark.isFilled ? .black : .primary)
                .padding(.horizontal, 12)
                // Keeps long texts clear of the mark in the corner.
                .padding(.vertical, cornerSize + 2)
                .frame(maxWidth: .infinity, minHeight: 150, maxHeight: .infinity)
                .background(face, in: shape)
                .overlay(alignment: .topTrailing) { corner }
                .clipShape(shape)
                .overlay {
                    shape.strokeBorder(border, style: StrokeStyle(lineWidth: 2, dash: mark == .missed ? [7, 5] : []))
                }
        }
        .buttonStyle(RevioRaisedContainerButtonStyle(
            cornerRadius: Self.cornerRadius, depth: RevioDesign.Size.buttonDepth, edge: edge))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: mark)
        .modifier(AnswerReaction(isCorrect: mark == .right ? true : mark == .wrong ? false : nil, style: .choice,
                                 delay: delay, cornerRadius: Self.cornerRadius, depth: RevioDesign.Size.buttonDepth))
        .accessibilityAddTraits(mark.isPicked ? [.isToggle, .isSelected] : .isToggle)
        .accessibilityValue(mark.accessibilityValue)
    }

    /// The mark in the corner, on a tab of its own until the whole tile is filled.
    private var corner: some View {
        Image(systemName: mark == .wrong ? "xmark" : "checkmark")
            .font(.system(size: cornerSize * 0.45, weight: .bold))
            .foregroundStyle(mark == .missed ? RevioDesign.Colors.correctAnswer : .black)
            .frame(width: cornerSize, height: cornerSize)
            .background(mark == .picked ? RevioDesign.Colors.correctAnswer : .clear,
                        in: UnevenRoundedRectangle(bottomLeadingRadius: 10))
            .scaleEffect(mark == .unpicked ? 0.3 : 1, anchor: .topTrailing)
            .opacity(mark == .unpicked ? 0 : 1)
            .accessibilityHidden(true)
    }

    private var face: Color {
        let neutral = Color(white: colorScheme == .dark ? 0.135 : 1)
        switch mark {
        case .unpicked, .missed: return neutral
        case .picked: return neutral.mix(with: RevioDesign.Colors.correctAnswer, by: 0.16)
        case .right: return RevioDesign.Colors.correctAnswer
        case .wrong: return RevioDesign.Colors.incorrectAnswerBorder
        }
    }

    private var border: Color {
        switch mark {
        case .unpicked: neutralEdge
        case .picked, .right, .missed: RevioDesign.Colors.correctAnswer
        case .wrong: RevioDesign.Colors.incorrectAnswerBorder
        }
    }

    /// The raised edge below the face. A missed answer keeps the gray one, so it does not look picked.
    private var edge: Color {
        switch mark {
        case .unpicked, .missed: neutralEdge
        case .picked: RevioDesign.Colors.correctAnswer
        case .right: RevioDesign.Colors.correctAnswer.mix(with: .black, by: 0.3)
        case .wrong: RevioDesign.Colors.incorrectAnswerFill
        }
    }

    private var neutralEdge: Color { Color(white: colorScheme == .dark ? 0.27 : 0.8) }
}

private extension OptionMark {
    var isPicked: Bool { self == .picked || self == .right || self == .wrong }
    /// The whole tile takes the colour of the result.
    var isFilled: Bool { self == .right || self == .wrong }

    var accessibilityValue: LocalizedStringKey {
        switch self {
        case .unpicked, .picked: ""
        case .right: "Correct"
        case .wrong: "Incorrect"
        case .missed: "Correct, but you missed it"
        }
    }
}

#if DEBUG
#Preview("Select All — Graded, Dark") { SelectAllGradedPreview().preferredColorScheme(.dark) }
#Preview("Select All — Graded, Light") { SelectAllGradedPreview().preferredColorScheme(.light) }

/// Tap the button to grade: one right pick, one wrong and two missed.
private struct SelectAllGradedPreview: View {
    @State private var answer = ["a", "b"]
    @State private var isGraded = true

    var body: some View {
        VStack(spacing: 32) {
            SelectAllExerciseView(
                options: [ExerciseOption(id: "a", text: "Sunlight"), ExerciseOption(id: "b", text: "Glucose"),
                          ExerciseOption(id: "c", text: "Water"), ExerciseOption(id: "d", text: "Carbon dioxide")],
                answer: $answer,
                correctOptions: isGraded ? ["a", "c", "d"] : nil
            )
            .disabled(isGraded)
            Button(isGraded ? "Try again" : "Check") { isGraded.toggle() }
        }
        .padding()
        .frame(maxHeight: .infinity)
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
    }
}
#endif
