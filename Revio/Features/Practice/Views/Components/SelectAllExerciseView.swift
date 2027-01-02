import SwiftUI

/// A grid of big tiles. More than one can be picked.
struct SelectAllExerciseView: View {
    /// Seconds between one right answer's jump and the next. Longer than for word tiles, to suit the larger ones.
    private static let stagger = 0.08
    private static let columns = 2
    private static let spacing = RevioDesign.Spacing.small

    let options: [ExerciseOption]
    @Binding var answer: [String]
    /// Nil until the answer is graded.
    var correctOptions: [String]? = nil

    var body: some View {
        let marks = options.map { OptionMark($0.id, picked: answer, correct: correctOptions) }

        VStack(spacing: Self.spacing) {
            ForEach(Array(stride(from: 0, to: options.count, by: Self.columns)), id: \.self) { start in
                HStack(spacing: Self.spacing) {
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
        // The tiles reach a little further out than the question above them.
        .padding(.horizontal, -RevioDesign.Spacing.xSmall)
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

    private static let cornerRadius = RevioDesign.Radius.card
    private static let minHeight: CGFloat = 240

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
                .foregroundStyle(mark == .picked ? .black : .primary)
                .padding(.horizontal, RevioDesign.Spacing.medium)
                .padding(.vertical, RevioDesign.Spacing.large)
                .frame(maxWidth: .infinity, minHeight: Self.minHeight, maxHeight: .infinity)
                .background(fill, in: shape)
                // Hides the raised edge behind the see-through fills.
                .background(RevioDesign.Colors.exerciseSessionBackground, in: shape)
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

    /// Graded answers look like those of multiple choice.
    private var fill: Color {
        switch mark {
        case .unpicked, .missed: .clear
        case .picked: RevioDesign.Colors.correctAnswer
        case .right: RevioDesign.Colors.correctAnswer.opacity(0.4)
        case .wrong: RevioDesign.Colors.incorrectAnswerFill.opacity(0.4)
        }
    }

    private var border: Color {
        switch mark {
        case .unpicked: neutralBorder
        case .picked, .right, .missed: RevioDesign.Colors.correctAnswer
        case .wrong: RevioDesign.Colors.incorrectAnswerBorder
        }
    }

    /// The raised edge below the face. A missed answer keeps the gray one, so it does not look picked.
    private var edge: Color {
        switch mark {
        case .unpicked, .missed: neutralBorder
        case .picked: RevioDesign.Colors.correctAnswerEdge
        case .right, .wrong: border
        }
    }

    private var neutralBorder: Color { ExerciseAnswerBox.neutralBorder(for: colorScheme) }
}

private extension OptionMark {
    var isPicked: Bool { self == .picked || self == .right || self == .wrong }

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
        VStack(spacing: RevioDesign.Spacing.section) {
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
