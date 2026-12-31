import Foundation

/// Correct answers in a row. It is only a celebration: the backend awards no XP for it.
enum Combo {
    /// A single correct answer is not a combo yet.
    static let shownFrom = 2
    /// Every fifth correct answer in a row gets the big celebration.
    static let strikeEvery = 5

    static func isStrike(_ count: Int) -> Bool { count > 0 && count.isMultiple(of: strikeEvery) }

    /// The combo after the last answer. Wrong answers and skipped questions end it.
    /// Self-graded flashcards and partly correct answers neither add to it nor end it.
    static func count(in rows: [PracticeSessionExercise]) -> Int {
        inAnswerOrder(rows).reduce(0) { count, row in
            guard let attempt = row.attempt else { return row.skipped_at == nil ? count : 0 }
            guard attempt.completed, let isCorrect = attempt.is_correct,
                  attempt.evaluation_method != "self_assessment",
                  attempt.assessment != "partially_correct" else { return count }
            return isCorrect ? count + 1 : 0
        }
    }

    /// A session opened from one of its exercises starts there, not at the first one.
    private static func inAnswerOrder(_ rows: [PracticeSessionExercise]) -> [PracticeSessionExercise] {
        let dated = rows.enumerated().map { ($0.element.skipped_at ?? $0.element.attempt?.created_at ?? .distantPast, $0.offset) }
        return dated.sorted { $0 < $1 }.map { rows[$0.1] }
    }
}
