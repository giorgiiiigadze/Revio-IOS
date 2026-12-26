import Foundation

/// One subject and its concepts, shown as a path of levels.
struct HomeSection: Identifiable {
    let id: String
    let number: Int
    let title: String
    let concepts: [HomeConcept]

    var completedCount: Int { concepts.count(where: \.isCompleted) }
    var tagline: String { SectionTaglines.line(forSection: number) }

    /// Finished concepts and the current one, then everything still ahead.
    func path(currentID: UUID?) -> (reached: [HomeConcept], upcoming: [HomeConcept]) {
        let isReached = { (concept: HomeConcept) in concept.isCompleted || concept.id == currentID }
        return (concepts.filter(isReached), concepts.filter { !isReached($0) })
    }
}

/// Short lines for the section banner. The order is shuffled once per launch, so each
/// section keeps its line while the app is open and neighbors never share one.
enum SectionTaglines {
    static let all = [
        // Friendly
        "Pick up where you left off",
        "A few minutes is plenty",
        "Ready when you are",
        "Small steps, big recall",
        "Let’s keep it fresh",
        // Playful
        "Your brain called. It’s ready.",
        "Dust off those brain cells",
        "Beat the forgetting curve",
        "Future you says thanks",
        "Use it or lose it",
        // Rev talking
        "Rev saved you a spot",
        "Rev is warmed up. You?",
        "Rev missed you a little",
        "Come on, Rev’s waiting",
        // Curious
        "How much do you remember?",
        "See what stuck",
        "What will click today?"
    ]

    private static let shuffled = all.shuffled()

    static func line(forSection number: Int) -> String {
        shuffled[(number - 1) % shuffled.count]
    }
}

/// What the main button does for a concept.
enum ConceptAction: Equatable {
    case resume(sessionID: UUID, remainingExercises: Int)
    case review
    case start
    case practiceAgain
}

extension ExerciseHomeModel {
    var sections: [HomeSection] {
        let concepts = concepts
        let grouped = Dictionary(grouping: concepts, by: \.subjectKey)
        var seen = Set<String>()
        let keys = concepts.map(\.subjectKey).filter { seen.insert($0).inserted }

        return keys.enumerated().map { index, key in
            let members = grouped[key, default: []]
            return HomeSection(
                id: key,
                number: index + 1,
                title: members.first?.subjectTitle ?? "",
                concepts: members
            )
        }
    }

    /// The concept to study next: the earliest due review, otherwise the first unfinished one.
    func currentConceptID(in section: HomeSection) -> UUID? {
        recommendedExercise(in: section.concepts)?.exercise.concept_id
            ?? section.concepts.first { !$0.isCompleted }?.id
    }

    func action(for concept: HomeConcept) -> ConceptAction {
        let savedSession = concept.exercises
            .compactMap { sessionProgress[$0.id] }
            .max { ($0.lastActivityAt ?? .distantPast) < ($1.lastActivityAt ?? .distantPast) }

        if let savedSession {
            return .resume(sessionID: savedSession.sessionID, remainingExercises: savedSession.remainingExercises)
        }
        if concept.dueCount > 0 { return .review }
        return concept.isCompleted ? .practiceAgain : .start
    }
}
