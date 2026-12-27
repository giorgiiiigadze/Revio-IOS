import XCTest
@testable import RevioCore

@MainActor
final class StreakTests: XCTestCase {
    private let fixture = PersistentPracticeTests()
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tbilisi")!
        calendar.firstWeekday = 2
        return calendar
    }()
    private func date(_ day: Int, month: Int = 12, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    /// 7 December 2026 is a Monday.
    func testWeekMarksStudiedAndFrozenDays() {
        let kinds: [String: StreakDay.Kind] = ["2026-12-06": .studied, "2026-12-08": .studied,
                                               "2026-12-09": .frozen, "2026-12-10": .studied]
        let week = StreakWeek(today: date(10, hour: 23), kinds: kinds, calendar: calendar)
        XCTAssertEqual(week.days.map(\.kind), [nil, .studied, .frozen, .studied, nil, nil, nil])
        XCTAssertEqual(week.days.map(\.isToday), [false, false, false, true, false, false, false])
        XCTAssertEqual(week.studiedCount, 2)
    }

    func testMonthDaysSitUnderTheirWeekdays() {
        XCTAssertEqual(StreakModel.dates(in: date(15), calendar: calendar).count, 31)
        XCTAssertEqual(StreakModel.dates(in: date(15, month: 2), calendar: calendar).count, 28)
        // 1 December 2026 is a Tuesday and 1 February 2026 is a Sunday.
        XCTAssertEqual(StreakModel.leadingBlanks(in: date(15), calendar: calendar), 1)
        XCTAssertEqual(StreakModel.leadingBlanks(in: date(15, month: 2), calendar: calendar), 6)
    }

    func testNewsPrefersTheBiggestEvent() {
        func news(used: Int = 0, earned: Bool = false, milestone: Int? = nil) -> String? {
            SessionStreak(current_streak: 7, extended: true, freezes_used: used,
                          freeze_earned: earned, milestone_reached: milestone).news
        }
        XCTAssertNil(news())
        XCTAssertEqual(news(used: 1), "A freeze saved your streak.")
        XCTAssertEqual(news(used: 1, earned: true), "You earned a streak freeze.")
        XCTAssertEqual(news(used: 1, earned: true, milestone: 7), "You reached a 7-day streak!")
    }

    func testPageLoadsSummaryAndMonthAndKeepsThemAfterAFailure() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = StreakModel(auth: auth)
        let month = Date(), today = RecallService.day(month)
        var failing = false, queries: [String: [String: String]] = [:]
        Stub.handler = { request in
            if failing { return (500, "{}") }
            let url = URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!
            queries[url.path] = Dictionary(uniqueKeysWithValues: (url.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            if url.path == "/api/streak/calendar/" {
                return (200, #"{"timezone":"UTC","days":[{"date":"\#(today)","kind":"studied"}]}"#)
            }
            return (200, #"{"current_streak":7,"longest_streak":12,"studied_today":true,"last_study_date":"\#(today)","freezes_available":1,"max_freezes":2,"days_until_next_freeze":7,"next_milestone":30,"day_ends_at":"2026-12-27T20:00:00Z","timezone":"UTC"}"#)
        }
        await model.refresh(month: month)
        XCTAssertEqual(model.summary?.current_streak, 7)
        XCTAssertEqual(model.kinds(in: month), [today: .studied])
        XCTAssertEqual(queries["/api/streak/"], ["timezone": TimeZone.current.identifier])
        let days = StreakModel.dates(in: month).map { RecallService.day($0) }
        XCTAssertEqual(queries["/api/streak/calendar/"],
                       ["timezone": TimeZone.current.identifier, "start_date": days.first!, "end_date": days.last!])
        failing = true
        await model.refresh(month: month)
        XCTAssertTrue(model.summaryFailed); XCTAssertTrue(model.monthFailed)
        XCTAssertEqual(model.summary?.current_streak, 7); XCTAssertNotNil(model.kinds(in: month))
    }

    func testHomeFlameFollowsTheServerAndSurvivesAFailedUpdate() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let model = ExerciseHomeModel(auth: auth)
        var studied = false, failing = false
        Stub.handler = { request in
            guard request.url!.path == "/api/streak", !failing else { return (500, "{}") }
            return (200, #"{"current_streak":3,"longest_streak":3,"studied_today":\#(studied),"freezes_available":0,"max_freezes":2,"next_milestone":7}"#)
        }
        await model.refreshAll()
        XCTAssertFalse(model.hasStudiedToday)
        studied = true
        await model.refreshAll()
        XCTAssertTrue(model.hasStudiedToday)
        failing = true
        await model.refreshAll()
        XCTAssertTrue(model.hasStudiedToday)
    }

    func testCompletingSendsTheTimezoneAndReadsTheServersStreakAndXP() async throws {
        let (auth, _) = try await WorkflowTests().make()
        var bodies: [String: [String: Any]] = [:]
        Stub.handler = { request in
            let path = request.url!.path
            if request.httpMethod == "POST" {
                bodies[String(path.split(separator: "/").last!)] = self.fixture.body(request)
                var result = self.fixture.result()
                result["xp"] = ["earned": 8, "bonus": 2, "total": 24, "brains_filled": 1]
                result["streak"] = ["current_streak": 7, "longest_streak": 12, "extended": true, "freezes_available": 1,
                                    "freezes_used": 0, "freeze_earned": true, "milestone_reached": 7, "timezone": "UTC"]
                return (200, self.fixture.json(result))
            }
            return (200, self.fixture.session([self.fixture.exercise(attempt: self.fixture.attempt())]))
        }
        let model = fixture.model(auth)
        await model.load()
        model.continueAfterFeedback()
        await model.finish()
        XCTAssertEqual(bodies["complete"] as? [String: String], ["timezone": TimeZone.current.identifier])
        XCTAssertEqual(model.xpEarned, 8); XCTAssertEqual(model.result?.xp?.total, 24)
        XCTAssertEqual(model.result?.streak?.milestone_reached, 7)

        // The backend rejects unknown fields when a session is ended early.
        let ended = fixture.model(auth)
        await ended.load()
        await ended.finish(abandon: true)
        XCTAssertEqual(bodies["abandon"]?.isEmpty, true)
    }
}
