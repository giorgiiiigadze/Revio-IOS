import Foundation

struct CoverSessionProgress {
    let sessionID: UUID
    let fraction: Double
    let remainingExercises: Int

    init(session: PracticeSession) {
        sessionID = session.id
        let remaining = session.exercises.count(where: { !$0.resolved })
        remainingExercises = remaining
        fraction = session.total_exercises > 0
            ? Double(session.total_exercises - remaining) / Double(session.total_exercises)
            : 0
    }
}

struct HomeExercise: Identifiable {
    let exercise: Exercise
    let sourceTitle: String
    var isAvailableNow = false
    var id: UUID { exercise.id }

    var firstStep: (title: String, icon: String) {
        switch exercise.content {
        case .multipleChoice: ("Choose an answer", "list.bullet")
        case .fillInBlank: ("Fill in the blank", "pencil.line")
        case .flashcard: ("Reveal the flashcard", "rectangle.on.rectangle")
        default: ("Recall the answer", "brain")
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
                "question": "How do neural networks learn during training?",
                "difficulty": "medium",
                "content": { "sentence": "Neural networks update their {{blank}} during training." }
            }
        ]
        """.utf8)
    return (try? JSONDecoder().decode([Exercise].self, from: data))?.map {
        HomeExercise(exercise: $0, sourceTitle: "Machine Learning")
    } ?? []
}
#endif
