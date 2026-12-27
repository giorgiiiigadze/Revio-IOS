import SwiftUI

struct PracticeCompletionView: View {
    let result: SessionResult
    let xpEarned: Int
    let loadXPTotal: () async -> Int?
    let done: () -> Void
    var body: some View {
        Text("Session complete").font(.title)
        XPReward(earned: xpEarned, loadTotal: loadXPTotal)
        Text("Total: \(result.total_exercises) · Answered: \(result.answered_exercises) · Skipped: \(result.skipped_exercises)")
        Text("Correct: \(result.correct_answers) · Partial: \(result.partially_correct_answers) · Incorrect: \(result.incorrect_answers)")
        if let accuracy = result.objective_accuracy_percentage {
            Text("Objective accuracy: \(accuracy.formatted(.number.precision(.fractionLength(0...2))))%")
        } else { Text("No objective accuracy is available for this session.") }
        if let score = result.average_objective_score { Text("Average objective score: \(score.formatted(.number.precision(.fractionLength(0...4))))") }
        Text("Session time: \(Duration.seconds(result.duration_seconds).formatted(.time(pattern: .minuteSecond)))")
        ForEach(FlashcardRating.allCases, id: \.self) { rating in
            if let count = result.flashcard_ratings[rating.rawValue], count > 0 { Text("\(rating.rawValue.capitalized): \(count) self-assessments") }
        }
        if let updates = result.recall_updates, !updates.isEmpty {
            Text("Future recalls have been automatically scheduled.")
            ForEach(updates) { update in
                VStack(alignment: .leading) { Text(update.concept_title); Text(update.next_review_at, format: .dateTime.month().day().hour().minute()).font(.subheadline) }
            }
        } else { Text("No recall dates changed in this session.") }
        Button("Return", action: done).modifier(ExercisePrimaryActionStyle())
    }
}
