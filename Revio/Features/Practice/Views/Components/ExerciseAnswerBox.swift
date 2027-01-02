import SwiftUI

/// The rounded box shared by answer choices and answer fields.
struct ExerciseAnswerBox: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    static let cornerRadius = RevioDesign.Radius.medium

    /// Nil keeps the neutral gray outline.
    var border: Color?
    var fill: Color?
    /// Turns true when the answer in this box is graded as right.
    var isRight = false
    /// Turns true when the answer in this box is graded as wrong and should react to it.
    var isWrong = false
    var reaction = AnswerReaction.Style.box
    var reactionDelay = 0.0

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)

        content
            .font(RevioDesign.Typography.answer)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, RevioDesign.Spacing.large)
            .padding(.vertical, RevioDesign.Spacing.medium)
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .background(fill?.opacity(0.4) ?? .clear, in: shape)
            .overlay {
                shape.strokeBorder(border ?? Self.neutralBorder(for: colorScheme), lineWidth: 2)
            }
            .contentShape(shape)
            .modifier(AnswerReaction(isCorrect: isRight ? true : isWrong ? false : nil, style: reaction,
                                     delay: reactionDelay, cornerRadius: Self.cornerRadius))
    }

    static func neutralBorder(for colorScheme: ColorScheme) -> Color {
        Color(.sRGB, white: colorScheme == .dark ? 67 / 255 : 0.8) // #434343 in dark mode
    }

    /// The outline of a tile while it is dragged.
    static func heldBorder(for colorScheme: ColorScheme) -> Color {
        Color(white: colorScheme == .dark ? 0.42 : 0.6)
    }

    /// The face of a tile while it is dragged, a little apart from the page.
    static func heldFill(for colorScheme: ColorScheme) -> Color {
        RevioDesign.Colors.exerciseSessionBackground.mix(with: colorScheme == .dark ? .white : .black, by: 0.05)
    }

    /// Gray for text that has not been chosen or typed yet, but still readable.
    static func neutralText(for colorScheme: ColorScheme) -> Color {
        Color(white: colorScheme == .dark ? 0.62 : 0.45)
    }
}
