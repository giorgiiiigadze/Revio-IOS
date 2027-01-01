import SwiftUI

/// The rounded box shared by answer choices and answer fields.
struct ExerciseAnswerBox: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    static let cornerRadius: CGFloat = 16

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
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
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
        Color(white: colorScheme == .dark ? 0.23 : 0.8)
    }

    /// Gray for text that has not been chosen or typed yet, but still readable.
    static func neutralText(for colorScheme: ColorScheme) -> Color {
        Color(white: colorScheme == .dark ? 0.62 : 0.45)
    }
}
