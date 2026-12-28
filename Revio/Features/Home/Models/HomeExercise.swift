import Foundation

struct CoverSessionProgress {
    let sessionID: UUID
    let fraction: Double
    let remainingExercises: Int
    let lastActivityAt: Date?

    init(session: PracticeSession) {
        self.init(sessionID: session.id, totalExercises: session.total_exercises,
                  remainingExercises: session.remainingExercises, lastActivityAt: session.lastActivityAt)
    }

    init(sessionID: UUID, totalExercises: Int, remainingExercises: Int, lastActivityAt: Date?) {
        self.sessionID = sessionID
        self.remainingExercises = remainingExercises
        self.lastActivityAt = lastActivityAt
        fraction = totalExercises > 0 ? Double(totalExercises - remainingExercises) / Double(totalExercises) : 0
    }
}

struct HomeConcept: Identifiable {
    let id: UUID
    let title: String
    let subjectID: UUID?
    let subjectTitle: String
    let illustrationKey: String?
    let exercises: [HomeExercise]
    let completedExerciseIDs: Set<UUID>
    var subjectKey: String {
        subjectID?.uuidString ?? subjectTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var palette: RevioBadgePalette = .blue

    var illustrationName: String? {
        switch illustrationKey {
        case "biology": "BiologyIllustration"
        case "computer_science", "machine_learning": "MachineLearningIllustration"
        default:
            subjectTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare("Machine Learning") == .orderedSame
                ? "MachineLearningIllustration" : nil
        }
    }

    var isCompleted: Bool { !exercises.isEmpty && completedCount == exercises.count }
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
    var illustrationKey: String?
    var id: UUID { exercise.id }

    var firstStepTitle: String {
        switch exercise.content {
        case .multipleChoice: "Choose an answer"
        case .fillInBlank: "Fill in the blank"
        case .wordPieces: "Build the missing word"
        case .flashcard: "Reveal the flashcard"
        case .matching: "Match the items"
        case .ordering: "Put the items in order"
        case .selectAll: "Select all that apply"
        case .multiBlank: "Fill in the blanks"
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
                     isAvailableNow: index != 1 && index != 4, conceptTitle: titles[index],
                     illustrationKey: index == 4 ? nil : "computer_science")
    } ?? []
}

/// One subject with a single exercise for each of its concepts.
@MainActor
var sectionPreviewExercises: [HomeExercise] {
    let titles = ["What Is Machine Learning?", "Training and Test Data", "Linear Regression", "Activation Functions",
                  "Backpropagation", "Convolutional Neural Networks", "Pooling Layers", "Overfitting"]
    return titles.enumerated().compactMap { index, title in
        let data = Data("""
            {
                "id": "00000000-0000-0000-0001-00000000000\(index)",
                "concept_id": "00000000-0000-0000-0002-00000000000\(index)",
                "exercise_type": "active_recall",
                "question": "\(title)",
                "difficulty": "medium",
                "content": {}
            }
            """.utf8)
        guard let exercise = try? JSONDecoder().decode(Exercise.self, from: data) else { return nil }
        return HomeExercise(exercise: exercise, sourceTitle: "Machine Learning", conceptTitle: title,
                            illustrationKey: "machine_learning")
    }
}
#endif
