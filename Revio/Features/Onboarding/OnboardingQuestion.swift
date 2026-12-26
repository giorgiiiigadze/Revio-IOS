import Foundation

struct OnboardingAnswer: Identifiable {
    let id: String
    let title: String
}

struct OnboardingQuestion: Identifiable {
    let id: String
    let prompt: String
    let answers: [OnboardingAnswer]
}

extension OnboardingQuestion {
    static let placeholders: [OnboardingQuestion] = [
        OnboardingQuestion(
            id: "motivation",
            prompt: "What do you want to achieve with Revio?",
            answers: [
                OnboardingAnswer(id: "exams", title: "Prepare for exams"),
                OnboardingAnswer(id: "school", title: "Keep up with school"),
                OnboardingAnswer(id: "skills", title: "Build a new skill"),
                OnboardingAnswer(id: "curious", title: "Explore my options")
            ]
        ),
        OnboardingQuestion(
            id: "goal",
            prompt: "What would help you most?",
            answers: [
                OnboardingAnswer(id: "remember", title: "Remember more"),
                OnboardingAnswer(id: "understand", title: "Understand new topics"),
                OnboardingAnswer(id: "practice", title: "Practice regularly"),
                OnboardingAnswer(id: "explore", title: "Explore something new")
            ]
        ),
        OnboardingQuestion(
            id: "study-time",
            prompt: "When do you like to study?",
            answers: [
                OnboardingAnswer(id: "morning", title: "In the morning"),
                OnboardingAnswer(id: "afternoon", title: "In the afternoon"),
                OnboardingAnswer(id: "evening", title: "In the evening"),
                OnboardingAnswer(id: "anytime", title: "Whenever I can")
            ]
        )
    ]
}
