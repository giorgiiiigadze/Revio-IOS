import Foundation

struct OnboardingAnswer: Identifiable {
    let id: String
    let title: String
    var mood = RevMood.happy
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
                OnboardingAnswer(id: "exams", title: "Prepare for exams", mood: .determined),
                OnboardingAnswer(id: "school", title: "Keep up with school"),
                OnboardingAnswer(id: "skills", title: "Build a new skill", mood: .excited),
                OnboardingAnswer(id: "curious", title: "Explore my options", mood: .curious)
            ]
        ),
        OnboardingQuestion(
            id: "goal",
            prompt: "What would help you most?",
            answers: [
                OnboardingAnswer(id: "remember", title: "Remember more"),
                OnboardingAnswer(id: "understand", title: "Understand new topics"),
                OnboardingAnswer(id: "practice", title: "Practice regularly", mood: .determined),
                OnboardingAnswer(id: "explore", title: "Explore something new", mood: .curious)
            ]
        ),
        OnboardingQuestion(
            id: "study-time",
            prompt: "When do you like to study?",
            answers: [
                OnboardingAnswer(id: "morning", title: "In the morning", mood: .excited),
                OnboardingAnswer(id: "afternoon", title: "In the afternoon"),
                OnboardingAnswer(id: "evening", title: "In the evening", mood: .sleepy),
                OnboardingAnswer(id: "anytime", title: "Whenever I can")
            ]
        )
    ]
}
