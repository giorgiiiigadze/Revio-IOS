import Foundation

@MainActor
struct StreakService {
    let auth: AuthService
    private var api: PracticeService { PracticeService(auth: auth) }

    func summary() async throws -> StreakSummary {
        try await api.read("streak/" + RecallService(auth: auth).query())
    }
    func calendar(from start: Date, to end: Date) async throws -> StreakCalendar {
        try await api.read("streak/calendar/" + RecallService(auth: auth).query(start: start, end: end))
    }
    /// The week around the day a session was finished.
    func week(containing today: Date) async throws -> StreakWeek {
        let dates = StreakWeek.dates(containing: today)
        guard let first = dates.first, let last = dates.last else { throw URLError(.badServerResponse) }
        return StreakWeek(today: today, kinds: try await calendar(from: first, to: last).kinds)
    }
}
