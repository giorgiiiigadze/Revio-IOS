import Foundation

/// One question in a session is worth extra XP: the hardest one, so the reward matches the effort.
enum BonusXP {
    static let amount = 2
    private static let minimumQuestions = 3
    private static let storageKey = "bonusXPBySession"

    /// Picks the same question every time a session is opened. Short sessions have no bonus,
    /// and flashcards cannot be one because they are self-graded.
    static func exerciseID(in session: PracticeSession) -> UUID? {
        let questions = session.exercises.map(\.exercise).filter { exercise in
            if exercise.exercise_type == "flashcard" { return false }
            switch exercise.content {
            case .invalid, .unsupported: return false
            default: return true
            }
        }
        guard questions.count >= minimumQuestions,
              let hardest = questions.map({ rank($0.difficulty) }).max() else { return nil }
        let candidates = questions.filter { rank($0.difficulty) == hardest }
        return candidates[Int(session.id.uuid.15) % candidates.count].id
    }

    private static func rank(_ difficulty: String) -> Int {
        ["easy": 0, "medium": 1, "hard": 2][difficulty.lowercased()] ?? 0
    }

    // The backend only reports how many answers were correct, so the bonus is remembered on this device.
    static func save(for session: UUID) {
        var saved = stored
        guard saved.updateValue(amount, forKey: session.uuidString) == nil else { return }
        UserDefaults.standard.set(saved, forKey: storageKey)
    }

    static func saved(for session: UUID) -> Int { stored[session.uuidString] ?? 0 }

    private static var stored: [String: Int] {
        UserDefaults.standard.dictionary(forKey: storageKey) as? [String: Int] ?? [:]
    }
}
