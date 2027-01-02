import SwiftUI

struct OnboardingQuestionView: View {
    let question: OnboardingQuestion
    @Binding var selectedAnswerID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            ForEach(question.answers) { answer in
                answerButton(answer)
            }
        }
    }

    private func answerButton(_ answer: OnboardingAnswer) -> some View {
        let selected = selectedAnswerID == answer.id

        return Button {
            selectedAnswerID = answer.id
        } label: {
            Text(answer.title)
        }
        .buttonStyle(OnboardingAnswerButtonStyle(isSelected: selected))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct OnboardingAnswerButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isSelected: Bool

    private let purple = Color(red: 183.0 / 255, green: 114.0 / 255, blue: 1)
    private let amber = Color(red: 1, green: 184.0 / 255, blue: 77.0 / 255)
    private var isDark: Bool { colorScheme == .dark }

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()

        configuration.label
            .font(RevioDesign.Typography.authAction)
            .foregroundStyle((isDark ? Color.white : .black).opacity(isSelected ? 1 : 0.6))
            .multilineTextAlignment(.center)
            .padding(.horizontal, RevioDesign.Spacing.xxLarge)
            .padding(.vertical, RevioDesign.Spacing.large)
            .frame(minHeight: RevioDesign.Size.controlMinHeight)
            .background {
                shape.fill(isDark ? RevioDesign.Colors.surface : Color(white: 0.97))
                    .overlay {
                        ZStack {
                            EllipticalGradient(
                                stops: [
                                    .init(color: purple.opacity(isDark ? 0.34 : 0.62), location: 0),
                                    .init(color: purple.opacity(isDark ? 0.18 : 0.35), location: 0.5),
                                    .init(color: purple.opacity(0), location: 0.94)
                                ],
                                center: UnitPoint(x: 1, y: 0.27),
                                endRadiusFraction: 0.62
                            )

                            EllipticalGradient(
                                stops: [
                                    .init(color: amber.opacity(isDark ? 0.23 : 0.48), location: 0),
                                    .init(color: amber.opacity(isDark ? 0.13 : 0.29), location: 0.5),
                                    .init(color: amber.opacity(0), location: 1)
                                ],
                                center: UnitPoint(x: 1, y: 0.76),
                                endRadiusFraction: 0.58
                            )
                        }
                        .opacity(isSelected ? 1 : 0)
                    }
                    .clipShape(shape)
            }
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: isSelected)
    }
}

#Preview("Question — Light") {
    @Previewable @State var answer: String? = nil

    OnboardingQuestionView(
        question: OnboardingQuestion.placeholders[0],
        selectedAnswerID: $answer
    )
    .preferredColorScheme(.light)
}

#Preview("Question — Dark") {
    @Previewable @State var answer: String? = "exams"

    OnboardingQuestionView(
        question: OnboardingQuestion.placeholders[0],
        selectedAnswerID: $answer
    )
    .preferredColorScheme(.dark)
}
