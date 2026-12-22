import Foundation

struct OnboardingAnswer: Identifiable {
    let id: String
    let title: String
    var mascotReaction: MascotReaction = .happy
}

struct OnboardingQuestion: Identifiable {
    let id: String
    let prompt: String
    let answers: [OnboardingAnswer]
}

extension OnboardingQuestion {
    static let placeholders: [OnboardingQuestion] = [
        OnboardingQuestion(
            id: "feeling",
            prompt: "How are you feeling today?",
            answers: [
                OnboardingAnswer(id: "delighted", title: "Delighted!"),
                OnboardingAnswer(id: "good", title: "Pretty good"),
                OnboardingAnswer(id: "curious", title: "Curious", mascotReaction: .surprised),
                OnboardingAnswer(id: "tired", title: "A little tired", mascotReaction: .sad)
            ]
        ),
        OnboardingQuestion(
            id: "goal",
            prompt: "What would you like to achieve?",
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
