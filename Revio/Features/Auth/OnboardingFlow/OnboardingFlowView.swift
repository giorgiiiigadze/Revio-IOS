import SwiftUI

struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let onComplete: () -> Void

    @State private var isCompactIntroduction = false
    @State private var questionIndex: Int?
    @State private var selections: [String: String] = [:]
    @State private var isMovingForward = true

    private let questions = OnboardingQuestion.placeholders

    var body: some View {
        ZStack {
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(questionIndex)
                .transition(pageTransition)
        }
    }

    private var pageTransition: AnyTransition {
        if reduceMotion { return .identity }

        return .asymmetric(
            insertion: .move(edge: isMovingForward ? .trailing : .leading),
            removal: .move(edge: isMovingForward ? .leading : .trailing)
        )
    }

    @ViewBuilder
    private var page: some View {
        if let index = questionIndex {
            let question = questions[index]

            OnboardingQuestionView(
                question: question,
                progress: Double(index + 1) / Double(questions.count),
                selectedAnswerID: Binding(
                    get: { selections[question.id] },
                    set: { selections[question.id] = $0 }
                ),
                onBack: { navigate(to: index > 0 ? index - 1 : nil) },
                onContinue: {
                    if index + 1 < questions.count {
                        navigate(to: index + 1)
                    } else {
                        onComplete()
                    }
                }
            )
        } else {
            WelcomeView(isCompact: $isCompactIntroduction) {
                navigate(to: 0)
            }
        }
    }

    private func navigate(to index: Int?) {
        isMovingForward = (index ?? -1) > (questionIndex ?? -1)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
            questionIndex = index
        }
    }
}

#Preview("Onboarding Flow") {
    OnboardingFlowView(onComplete: {})
}
