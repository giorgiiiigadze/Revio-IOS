import Foundation

struct CoverSessionProgress {
    let sessionID: UUID
    let fraction: Double
    let remainingExercises: Int
    let hasStarted: Bool
    let homeResumeDeadline: Date?

    init(session: PracticeSession) {
        sessionID = session.id
        hasStarted = session.hasStarted
        remainingExercises = session.remainingExercises
        fraction = session.progress
        homeResumeDeadline = HomeSessionVisibility.deadline(for: session.lastActivityAt)
    }

    func canResumeOnHome(at date: Date) -> Bool {
        hasStarted && homeResumeDeadline.map { $0 > date } != false
    }
}

struct HomeConcept: Identifiable {
    let id: UUID
    let title: String
    let subjectID: UUID?
    let subjectTitle: String
    let exercises: [HomeExercise]
    let completedExerciseIDs: Set<UUID>
    var subjectKey: String {
        subjectID?.uuidString ?? subjectTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var palette: RevioBadgePalette { .forBadge(subjectKey) }

    var completedCount: Int { exercises.count { completedExerciseIDs.contains($0.id) } }
    var dueCount: Int { exercises.count(where: \.isAvailableNow) }
}

struct HomeExercise: Identifiable {
    let exercise: Exercise
    let sourceTitle: String
    var isAvailableNow = false
    var conceptTitle = "Practice concept"
    var subjectTitle: String?
    var subjectID: UUID?
    var id: UUID { exercise.id }

    var firstStepTitle: String {
        switch exercise.content {
        case .multipleChoice: "Choose an answer"
        case .fillInBlank: "Fill in the blank"
        case .flashcard: "Reveal the flashcard"
        default: "Recall the answer"
        }
    }
}

#if DEBUG
@MainActor
var homePreviewExercises: [HomeExercise] {
    let data = Data("""
        [
            {
                "id": "00000000-0000-0000-0000-000000000001",
                "concept_id": "00000000-0000-0000-0000-000000000004",
                "exercise_type": "active_recall",
                "question": "What are CNNs and how does modern technology use them?",
                "difficulty": "medium",
                "content": {}
            },
            {
                "id": "00000000-0000-0000-0000-000000000002",
                "concept_id": "00000000-0000-0000-0000-000000000005",
                "exercise_type": "flashcard",
                "question": "What does a pooling layer do?",
                "difficulty": "easy",
                "content": {}
            },
            {
                "id": "00000000-0000-0000-0000-000000000003",
                "concept_id": "00000000-0000-0000-0000-000000000006",
                "exercise_type": "fill_in_blank",
                "question": "What does ReLU return for a negative input?",
                "difficulty": "medium",
                "content": { "sentence": "For a negative input, ReLU returns {{blank}}." }
            },
            {
                "id": "00000000-0000-0000-0000-000000000007",
                "concept_id": "00000000-0000-0000-0000-000000000006",
                "exercise_type": "active_recall",
                "question": "Why do neural networks use nonlinear activation functions?",
                "difficulty": "medium",
                "content": {}
            },
            {
                "id": "00000000-0000-0000-0000-000000000008",
                "concept_id": "00000000-0000-0000-0000-000000000009",
                "exercise_type": "active_recall",
                "question": "What happens to current if resistance doubles at a fixed voltage?",
                "difficulty": "easy",
                "content": {}
            }
        ]
        """.utf8)
    let titles = ["Convolutional Neural Networks", "Pooling Layers", "Activation Functions", "Activation Functions", "Ohm’s Law"]
    return (try? JSONDecoder().decode([Exercise].self, from: data))?.enumerated().map { index, exercise in
        HomeExercise(exercise: exercise, sourceTitle: index == 4 ? "Electric Circuits" : "Machine Learning",
                     isAvailableNow: index != 1 && index != 4, conceptTitle: titles[index])
    } ?? []
}
#endif
