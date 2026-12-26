import SwiftUI

struct MultipleChoiceExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme

    let options: [ExerciseOption]
    @Binding var answer: String
    var correctOption: String? = nil
    var isIncorrect = false

    var body: some View {
        VStack(spacing: 12) {
            ForEach(options) { option in
                optionButton(option)
            }
        }
    }

    private func optionButton(_ option: ExerciseOption) -> some View {
        let selected = answer == option.id
        let correct = correctOption == option.id
        let incorrectSelection = selected && isIncorrect && !correct
        let highlighted = selected || correct
        let fill = incorrectSelection ? RevioDesign.Colors.incorrectAnswerFill : RevioDesign.Colors.correctAnswer
        let border = incorrectSelection ? RevioDesign.Colors.incorrectAnswerBorder : RevioDesign.Colors.correctAnswer
        let neutralBorder = Color(white: colorScheme == .dark ? 0.23 : 0.8)
        let shape = RoundedRectangle(cornerRadius: 16)

        return Button {
            answer = option.id
        } label: {
            Text(option.text)
                .font(RevioDesign.Typography.authPrompt)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
                .background(highlighted ? fill.opacity(0.4) : .clear, in: shape)
                .overlay { shape.strokeBorder(highlighted ? border : neutralBorder, lineWidth: 2) }
                .contentShape(shape)
        }
        .buttonStyle(RevioPlainButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(correct ? "Correct option" : incorrectSelection ? "Your incorrect selection" : "")
    }
}
