import SwiftUI

struct MultipleChoiceExerciseView: View {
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
        let accent = incorrectSelection ? RevioDesign.Colors.error : Color("GreenStrong")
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
                .background(highlighted ? accent.opacity(0.38) : .clear, in: shape)
                .overlay { shape.strokeBorder(highlighted ? accent : Color(white: 0.23), lineWidth: 2) }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(correct ? "Correct option" : incorrectSelection ? "Your incorrect selection" : "")
    }
}
