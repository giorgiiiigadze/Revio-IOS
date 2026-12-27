import Foundation
import Observation

/// Loads the streak page: the summary, and one calendar month at a time.
@MainActor @Observable
final class StreakModel {
    private let auth: AuthService?
    private(set) var summary: StreakSummary?
    private(set) var summaryFailed = false
    private(set) var monthFailed = false
    private var months: [String: [String: StreakDay.Kind]] = [:]

    init(auth: AuthService?) { self.auth = auth }

    #if DEBUG
    init(summary: StreakSummary, month: Date, kinds: [String: StreakDay.Kind]) {
        auth = nil
        self.summary = summary
        months[Self.key(month)] = kinds
    }
    #endif

    /// Nil until that month has loaded.
    func kinds(in month: Date) -> [String: StreakDay.Kind]? { months[Self.key(month)] }

    /// Failures keep whatever was shown before.
    func refresh(month: Date) async {
        async let summary: Void = refreshSummary()
        async let days: Void = refreshMonth(month)
        _ = await (summary, days)
    }

    private func refreshSummary() async {
        guard let auth, auth.hasSession else { return }
        do {
            let loaded = try await StreakService(auth: auth).summary()
            guard !Task.isCancelled else { return }
            summary = loaded; summaryFailed = false
        } catch {
            guard !Task.isCancelled else { return }
            summaryFailed = true
        }
    }

    private func refreshMonth(_ month: Date) async {
        guard let auth, auth.hasSession else { return }
        monthFailed = false
        let dates = Self.dates(in: month)
        guard let first = dates.first, let last = dates.last else { return }
        do {
            let loaded = try await StreakService(auth: auth).calendar(from: first, to: last)
            guard !Task.isCancelled else { return }
            months[Self.key(month)] = loaded.kinds
        } catch {
            guard !Task.isCancelled else { return }
            monthFailed = true
        }
    }

    static func dates(in month: Date, calendar: Calendar = .streak) -> [Date] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let days = calendar.range(of: .day, in: .month, for: month) else { return [] }
        return days.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: start) }
    }

    /// Empty cells before the first day, so that it sits under its weekday.
    static func leadingBlanks(in month: Date, calendar: Calendar = .streak) -> Int {
        guard let first = dates(in: month, calendar: calendar).first else { return 0 }
        return (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
    }

    private static func key(_ month: Date) -> String { String(RecallService.day(month).prefix(7)) }
}
