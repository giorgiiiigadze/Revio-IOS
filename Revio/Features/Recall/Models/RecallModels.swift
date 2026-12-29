import Foundation

enum RecallScope: Equatable {
    case all, subject(UUID), concept(UUID)
    /// A review of the concept that asks this exercise.
    case exercise(UUID, concept: UUID)
    var scope: String { switch self { case .all: return "all"; case .subject: return "subject"; case .concept, .exercise: return "concept" } }
    var id: UUID? { switch self { case .all: return nil; case .subject(let id), .concept(let id), .exercise(_, let id): return id } }
    var exerciseID: UUID? {
        if case .exercise(let id, _) = self { return id }
        return nil
    }
    var key: String { "recall:\(scope):\(id?.uuidString ?? "all")" + (exerciseID.map { ":\($0.uuidString)" } ?? "") }
}
struct RecallSummary: Decodable {
    let overdue_count: Int
    let due_today_count: Int
    let available_now_count: Int
    let upcoming_count: Int
    let completed_today_count: Int
    let next_recall_at: Date?
    let timezone: String
    var hasHistory: Bool { available_now_count + due_today_count + upcoming_count + completed_today_count > 0 || next_recall_at != nil }
}
struct RecallLabel: Decodable {
    let id: UUID
    let title: String
    let illustration_key: String?
}
struct RecallState: Decodable, Identifiable {
    let id: UUID
    let concept_id: UUID
    let concept_title: String
    let subject: RecallLabel
    let topic: RecallLabel
    let last_reviewed_at: Date?
    let next_review_at: Date
    let review_count: Int
}
struct RecallReview: Decodable, Identifiable {
    let id: UUID
    let concept_id: UUID
    let concept_title: String
    let rating: String
    let reviewed_at: Date
    let next_due_at: Date
}
struct ConceptRecall: Decodable {
    let status: String
    let concept_id: UUID
    let recall_state: RecallState?
}
struct RecallCalendarDay: Decodable, Identifiable {
    let date: String
    var id: String { date }
    let recall_count: Int
}
struct RecallCalendar: Decodable { let timezone: String; let days: [RecallCalendarDay] }
