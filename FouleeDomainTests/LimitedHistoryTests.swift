import Foundation
import Testing
@testable import FouleeDomain

/// A Santé history opened only in part (#1055): the streak says « au moins ».
@Suite("Limited history")
struct LimitedHistoryTests {
    private let calendar = Calendar.current
    private let goal = 20

    private var today: Date { calendar.startOfDay(for: Date(timeIntervalSince1970: 1_716_940_800)).addingTimeInterval(18 * 3_600) }

    private func daysAgo(_ count: Int) -> Date {
        calendar.date(byAdding: .day, value: -count, to: calendar.startOfDay(for: today))!
    }

    /// `met` days met in a row through yesterday, today unfinished, over a
    /// window of `window` readable days.
    private func history(met: Int, window: Int) -> [DailyMinutes] {
        (0..<window).map { back in
            DailyMinutes(date: daysAgo(back), minutes: back == 0 ? 5 : back <= met ? 30 : 0)
        }
    }

    private func reaches(_ history: [DailyMinutes], readsFrom: Date?) -> Bool {
        StreakCalculator.reachesHistoryStart(
            history: history,
            goalMinutes: goal,
            activeDays: Set(Weekday.allCases),
            today: today,
            readsFrom: readsFrom,
            calendar: calendar
        )
    }

    @Test("A streak back to the first shared day is at least that long")
    func reachesTheLimit() {
        #expect(reaches(history(met: 29, window: 30), readsFrom: daysAgo(29)))
    }

    @Test("A streak a missed day ended is exact")
    func endsSooner() {
        #expect(!reaches(history(met: 10, window: 30), readsFrom: daysAgo(29)))
    }

    @Test("The whole history leaves the streak exact")
    func wholeHistory() {
        #expect(!reaches(history(met: 29, window: 30), readsFrom: nil))
    }

    @Test("No streak is never « at least »")
    func noStreak() {
        #expect(!reaches(history(met: 0, window: 30), readsFrom: daysAgo(29)))
    }

    @Test("The Bilan's summary carries the limit")
    func summary() {
        let summary = StreakSummary.make(
            history: history(met: 29, window: 30),
            goalMinutes: goal,
            activeDays: Set(Weekday.allCases),
            today: today,
            readsFrom: daysAgo(29)
        )

        #expect(summary.isHistoryLimited)
        #expect(summary.currentIsAtLeast)
        #expect(summary.current == 29)
    }
}
