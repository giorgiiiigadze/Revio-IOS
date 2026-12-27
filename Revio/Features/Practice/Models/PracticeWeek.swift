import Foundation

/// The days of one week, marking those with a finished session.
struct PracticeWeek: Equatable {
    struct Day: Identifiable, Equatable {
        let date: Date
        let isPracticed: Bool
        let isToday: Bool
        var id: Date { date }
    }

    let days: [Day]
    var practicedCount: Int { days.count(where: \.isPracticed) }

    /// The week to celebrate when a session is the first one finished on its day, otherwise nil.
    static func relit(by sessionID: UUID, in sessions: [CompletedSession], calendar: Calendar = .current) -> PracticeWeek? {
        // Skipping every exercise is not practice.
        let practiced = sessions.filter { $0.results.answered_exercises > 0 }
        guard let session = practiced.first(where: { $0.id == sessionID }) else { return nil }
        let today = calendar.startOfDay(for: session.results.completed_at)
        let otherDays = Set(practiced.filter { $0.id != sessionID }.map { calendar.startOfDay(for: $0.results.completed_at) })
        guard !otherDays.contains(today),
              let week = calendar.dateInterval(of: .weekOfYear, for: today) else { return nil }

        return PracticeWeek(days: (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: week.start) else { return nil }
            let day = calendar.startOfDay(for: date)
            return Day(date: day, isPracticed: day == today || otherDays.contains(day), isToday: day == today)
        })
    }
}
