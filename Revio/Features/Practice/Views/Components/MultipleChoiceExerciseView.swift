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
        let accent = RevioDesign.Colors.brand
        let shape = RoundedRectangle(cornerRadius: 16)

        return Button {
            answer = option.id
        } label: {
            Text(option.text)
                .font(RevioDesign.Typography.authPrompt)
                .multilineTextAlignment(.leading)
                .padding(.trailing, correct || incorrectSelection ? 28 : 0)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
                .background(highlighted ? accent.opacity(0.38) : .clear, in: shape)
                .overlay { shape.strokeBorder(highlighted ? accent : Color(white: 0.23), lineWidth: 2) }
                .overlay(alignment: .trailing) {
                    if correct || incorrectSelection {
                        Image(systemName: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .padding(.trailing, 16)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(correct ? "Correct option" : incorrectSelection ? "Your incorrect selection" : "")
    }
}
