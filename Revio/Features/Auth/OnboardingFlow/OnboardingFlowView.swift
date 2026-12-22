import SwiftUI

struct OnboardingFlowView: View {
    let onComplete: () -> Void

    @State private var questionIndex: Int?
    @State private var selections: [String: String] = [:]

    private let questions = OnboardingQuestion.placeholders

    var body: some View {
        if let index = questionIndex {
            let question = questions[index]

            OnboardingQuestionView(
                question: question,
                progress: Double(index + 1) / Double(questions.count),
                selectedAnswerID: Binding(
                    get: { selections[question.id] },
                    set: { selections[question.id] = $0 }
                ),
                onBack: { questionIndex = index > 0 ? index - 1 : nil },
                onContinue: {
                    if index + 1 < questions.count {
                        questionIndex = index + 1
                    } else {
                        onComplete()
                    }
                }
            )
        } else {
            OnboardingView {
                questionIndex = 0
            }
        }
    }
}

#Preview("Onboarding Flow") {
    OnboardingFlowView(onComplete: {})
}
