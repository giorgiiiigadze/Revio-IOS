import Foundation

/// The streak as it stands now. The backend applies missed days and freezes.
struct StreakSummary: Decodable, Equatable {
    let current_streak: Int
    let longest_streak: Int
    let studied_today: Bool
    let freezes_available: Int
    let max_freezes: Int
    let next_milestone: Int?
}

/// A local date that kept the streak alive.
struct StreakDay: Decodable, Equatable {
    enum Kind: String, Decodable { case studied, frozen }
    /// `yyyy-MM-dd`, in the timezone sent with the request.
    let date: String
    let kind: Kind
}

struct StreakCalendar: Decodable {
    let days: [StreakDay]
    var kinds: [String: StreakDay.Kind] {
        Dictionary(days.map { ($0.date, $0.kind) }, uniquingKeysWith: { first, _ in first })
    }
}

/// What finishing a session did to the streak.
struct SessionStreak: Decodable {
    let current_streak: Int
    /// True only for the session that made the day count.
    let extended: Bool
    let freezes_used: Int
    let freeze_earned: Bool
    let milestone_reached: Int?

    /// The most notable news from this session, or nil on an ordinary day.
    var news: String? {
        if let milestone_reached { return "You reached a \(milestone_reached)-day streak!" }
        if freeze_earned { return "You earned a streak freeze." }
        if freezes_used > 0 {
            return freezes_used == 1 ? "A freeze saved your streak." : "\(freezes_used) freezes saved your streak."
        }
        return nil
    }
}

extension Calendar {
    /// The backend counts Gregorian dates. Weeks still start on the person's usual day.
    nonisolated static var streak: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }
}
