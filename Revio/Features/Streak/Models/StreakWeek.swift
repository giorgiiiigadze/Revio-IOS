import Foundation

/// The days of one week, marking those that kept the streak.
struct StreakWeek: Equatable {
    struct Day: Identifiable, Equatable {
        let date: Date
        let kind: StreakDay.Kind?
        let isToday: Bool
        var id: Date { date }
    }

    let days: [Day]
    var studiedCount: Int { days.count { $0.kind == .studied } }

    static func dates(containing today: Date, calendar: Calendar = .streak) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    init(days: [Day]) { self.days = days }

    init(today: Date, kinds: [String: StreakDay.Kind], calendar: Calendar = .streak) {
        days = Self.dates(containing: today, calendar: calendar).map { date in
            Day(date: date, kind: kinds[RecallService.day(date, timezone: calendar.timeZone)],
                isToday: calendar.isDate(date, inSameDayAs: today))
        }
    }
}
