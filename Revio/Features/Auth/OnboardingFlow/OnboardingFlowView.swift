import SwiftUI

struct OnboardingFlowView: View {
    let onComplete: () -> Void

    @State private var stage = WelcomeView.Stage.welcome
    @State private var selections: [String: String] = [:]

    private let questions = OnboardingQuestion.placeholders

    var body: some View {
        let index = stage.questionIndex ?? 0
        let question = questions[index]

        WelcomeView(
            stage: $stage,
            question: question,
            selectedAnswerID: $selections[question.id],
            progress: progress(at: index),
            onContinue: {
                if index + 1 < questions.count {
                    stage = .question(index + 1)
                } else {
                    onComplete()
                }
            }
        )
    }

    private func progress(at index: Int) -> Double {
        let fraction = Double(index) / Double(max(questions.count - 1, 1))
        return 0.07 + 0.93 * fraction * fraction
    }
}

#Preview("Onboarding Flow") {
    OnboardingFlowView(onComplete: {})
}
