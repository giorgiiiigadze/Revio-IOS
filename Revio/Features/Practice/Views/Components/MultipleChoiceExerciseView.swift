import SwiftUI

struct MultipleChoiceExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme

    let options: [ExerciseOption]
    @Binding var answer: String
    var correctOption: String? = nil
    var isIncorrect = false

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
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

        return Button {
            answer = option.id
        } label: {
            Text(option.text)
                .foregroundStyle(highlighted ? .primary : ExerciseAnswerBox.neutralText(for: colorScheme))
                .modifier(ExerciseAnswerBox(border: highlighted ? border : nil, fill: highlighted ? fill : nil,
                                            isRight: selected && correct, isWrong: incorrectSelection,
                                            reaction: .choice))
        }
        .buttonStyle(RevioPlainButtonStyle())
        // Jumps in front of the choice above it.
        .zIndex(selected ? 1 : 0)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(correct ? "Correct option" : incorrectSelection ? "Your incorrect selection" : "")
    }
}
