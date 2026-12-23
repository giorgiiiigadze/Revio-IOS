import SwiftUI

struct OnboardingQuestionView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let question: OnboardingQuestion
    let progress: Double
    @Binding var selectedAnswerID: String?
    let onBack: () -> Void
    let onContinue: () -> Void

    private var selectedAnswer: OnboardingAnswer? {
        question.answers.first { $0.id == selectedAnswerID }
    }

    private var isDark: Bool { colorScheme == .dark }
    private var background: Color { isDark ? RevioDesign.Colors.background : .white }
    private let accent = Color(red: 0, green: 57.0 / 255.0, blue: 1)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: RevioDesign.Spacing.medium) {
                    Image("RevMascot")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                        .accessibilityHidden(true)

                    Text(question.prompt)
                        .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(question.answers) { answer in
                        answerButton(answer)
                    }
                }
            }
            .frame(maxWidth: RevioDesign.Size.contentMaxWidth, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, RevioDesign.Spacing.large)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.top)
        .id(question.id)
        .safeAreaInset(edge: .top, spacing: 0) {
            header
                .background(background)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button("Continue", action: onContinue)
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: isDark ? .white : Color(white: 28.0 / 255.0),
                    edge: isDark ? RevioDesign.Colors.actionEdge : Color(white: 157.0 / 255.0),
                    foreground: isDark ? .black : .white
                ))
                .disabled(selectedAnswer == nil)
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, 20)
                .padding(.vertical, RevioDesign.Spacing.small)
                .frame(maxWidth: .infinity)
                .background(background)
        }
        .background(background.ignoresSafeArea())
    }

    private var header: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
            }
            .buttonStyle(RevioPlainButtonStyle())
            .accessibilityLabel("Back")

            ExerciseProgressTrack(
                progress: progress,
                fillColor: isDark ? RevioDesign.Colors.brandEdge : accent,
                fillEdgeColor: isDark ? accent : RevioDesign.Colors.brandEdge,
                barHeight: 6
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: progress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Onboarding progress")
            .accessibilityValue(Text(min(max(progress, 0), 1), format: .percent.precision(.fractionLength(0))))
        }
        .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
    }

    private func answerButton(_ answer: OnboardingAnswer) -> some View {
        let selected = selectedAnswerID == answer.id

        return Button {
            selectedAnswerID = answer.id
        } label: {
            Text(answer.title)
                .font(.body.weight(.semibold))
                .foregroundStyle(selected ? Color.white : Color.secondary)
                .multilineTextAlignment(.leading)
                .padding(20)
                .frame(minHeight: RevioDesign.Size.controlMinHeight)
                .background(selected ? accent : (isDark ? RevioDesign.Colors.surface : Color(red: 249.0 / 255.0, green: 248.0 / 255.0, blue: 250.0 / 255.0)), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview("Question — Light") {
    @Previewable @State var answer: String? = nil

    OnboardingQuestionView(
        question: OnboardingQuestion.placeholders[0], progress: 0.8,
        selectedAnswerID: $answer, onBack: {}, onContinue: {}
    )
    .preferredColorScheme(.light)
}

#Preview("Question — Dark") {
    @Previewable @State var answer: String? = "delighted"

    OnboardingQuestionView(
        question: OnboardingQuestion.placeholders[0], progress: 0.8,
        selectedAnswerID: $answer, onBack: {}, onContinue: {}
    )
    .preferredColorScheme(.dark)
}
