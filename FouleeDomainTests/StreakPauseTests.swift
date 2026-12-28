import Foundation
import Testing
@testable import FouleeDomain

/// « Faire une pause » (#753): the streak neither grows nor breaks.
@Suite("Streak pause")
struct StreakPauseTests {
    private let calendar = Calendar.iso8601Monday
    private let everyDay = Set(Weekday.allCases)

    /// 28 December 2026, a Monday, in the morning.
    private var today: Date { CalendarDay(text: "2026-12-28")!.start(in: calendar).addingTimeInterval(9 * 3_600) }

    private func day(_ text: String) throws -> CalendarDay { try #require(CalendarDay(text: text)) }

    private func pause(_ first: String, _ last: String, isOver: Bool = false) throws -> StreakPause {
        try #require(StreakPause(from: day(first), through: day(last), isOver: isOver))
    }

    /// `values`, one per day, the last one today.
    private func history(_ values: [Int]) -> [DailyMinutes] {
        values.enumerated().map { index, minutes in
            DailyMinutes(date: calendar.startOfDay(index - values.count + 1, daysFrom: today), minutes: minutes)
        }
    }

    private func streak(_ values: [Int], _ pauses: [StreakPause]) -> Int {
        let history = history(values)
        let settled = pauses.settled(history: history, goalMinutes: 20, today: today, calendar: calendar)
        return StreakCalculator.current(
            history: history, goalMinutes: 20, activeDays: everyDay, paused: settled.days(calendar: calendar),
            today: today, calendar: calendar
        )
    }

    @Test("Paused days neither count nor break the streak, nor the record")
    func frozen() throws {
        let values = [30, 30, 30, 0, 0, 30, 0]
        let paused = try [pause("2026-12-25", "2026-12-26", isOver: true)]
        #expect(streak(values, []) == 1)
        #expect(streak(values, paused) == 4)
        #expect(StreakCalculator.best(
            history: history(values), goalMinutes: 20, paused: paused.days(calendar: calendar), calendar: calendar
        ) == 4)
    }

    @Test("The first day the goal is reached ends the pause: a day missed after it breaks the streak")
    func endedByTheGoal() throws {
        let paused = try [pause("2026-12-24", "2026-12-30")]
        // Back on the 26th, then nothing on the 27th.
        let values = [30, 30, 0, 0, 30, 0, 0]
        let settled = paused.settled(history: history(values), goalMinutes: 20, today: today, calendar: calendar)
        #expect(try settled == [pause("2026-12-24", "2026-12-25", isOver: true)])
        #expect(streak(values, paused) == 0)
        #expect(settled.current(at: today, calendar: calendar) == nil)
    }

    @Test("A pause over stays as it was lived when the goal is lowered")
    func overIsFinal() throws {
        let paused = try [pause("2026-12-24", "2026-12-26", isOver: true)]
        let settled = paused.settled(history: history([10, 10, 10, 10, 10]), goalMinutes: 10, today: today, calendar: calendar)
        #expect(settled == paused)
    }

    @Test("A pause is over once its last day is, forgotten after the history, and kept while it runs")
    func ends() throws {
        let paused = try [
            pause("2025-01-01", "2025-01-03", isOver: true), pause("2026-12-20", "2026-12-22"), pause("2026-12-28", "2026-12-30"),
        ]
        let settled = paused.settled(history: [], goalMinutes: 20, today: today, calendar: calendar)
        #expect(try settled == [pause("2026-12-20", "2026-12-22", isOver: true), pause("2026-12-28", "2026-12-30")])
        #expect(settled.current(at: today, calendar: calendar) == settled.last)
    }

    @Test("Each length, from today, or from tomorrow once the goal is reached", arguments: [
        (StreakPause.Length.today, "2026-12-28", "2026-12-29"),
        (.threeDays, "2026-12-30", "2026-12-31"),
        (.week, "2027-01-03", "2027-01-04"),
        (.untilReturn, "2027-01-26", "2027-01-27"),
    ])
    func lengths(length: StreakPause.Length, last: String, lastWhenMet: String) throws {
        let now = StreakPause(length, at: today, isGoalMet: false, calendar: calendar)
        #expect(try now == pause("2026-12-28", last))
        #expect(try StreakPause(length, at: today, isGoalMet: true, calendar: calendar) == pause("2026-12-29", lastWhenMet))
        #expect(now.isOpenEnded == (length == .untilReturn))
    }

    @Test("« Reprendre » ends it yesterday, and forgets one begun today")
    func resumed() throws {
        let over = try pause("2026-12-01", "2026-12-03", isOver: true)
        #expect(try [over, pause("2026-12-26", "2027-01-05")].resumed(at: today, calendar: calendar)
            == [over, pause("2026-12-26", "2026-12-27", isOver: true)])
        #expect(try [over, pause("2026-12-28", "2027-01-05")].resumed(at: today, calendar: calendar) == [over])
    }

    @Test("Stored as text; anything else reads as nothing, and none outlives its limit")
    func text() throws {
        for pause in try [pause("2026-12-28", "2027-01-03"), pause("2026-12-28", "2026-12-28", isOver: true)] {
            #expect(StreakPause(text: pause.text) == pause)
            #expect(try JSONDecoder().decode([StreakPause].self, from: JSONEncoder().encode([pause])) == [pause])
        }
        let unreadable = [
            "", "2026-12-28", "2026-12-28/2026-12-27", "2026-02-31/2026-03-02",
            "2026-12-28/2026-12-29/late", "+026-12-28/2026-12-29",
        ]
        for text in unreadable {
            #expect(StreakPause(text: text) == nil, "\(text)")
        }
        #expect(try StreakPause(text: "2026-12-28/9999-12-31") == pause("2026-12-28", "2027-01-26"))
    }

    @Test("The same days in another time zone and another calendar")
    func travelling() throws {
        var bangkok = Calendar(identifier: .buddhist)
        bangkok.timeZone = try #require(TimeZone(identifier: "Asia/Bangkok"))
        let start = try day("2026-12-28").start(in: bangkok)
        #expect(start == bangkok.startOfDay(for: start))
        #expect(try CalendarDay(start, calendar: bangkok) == day("2026-12-28"))
    }

    @Test("The Bilan and the week leave paused days out, unless the goal was reached")
    func recap() throws {
        // Sunday 27: read on that day, Monday to Sunday.
        let sunday = calendar.startOfDay(-1, daysFrom: today)
        let values = [30, 0, 0, 30, 0, 0, 0]
        let minutes = values.enumerated().map { DailyMinutes(date: calendar.startOfDay($0 - 6, daysFrom: sunday), minutes: $1) }
        let paused = try [pause("2026-12-22", "2026-12-24", isOver: true)].days(calendar: calendar)
        let recap = Recap.make(
            period: .current(.week, at: sunday, calendar: calendar), from: Recap.Inputs(minutes: minutes),
            goalMinutes: 20, activeDays: everyDay, paused: paused, calendar: calendar
        )
        #expect((recap.goalDaysMet, recap.goalDaysPlanned) == (2, 5))
        let strip = WeekStrip(recap: recap, activeDays: everyDay, paused: paused, now: sunday, calendar: calendar)
        #expect(strip.days.map(\.state) == [.kept, .rest, .rest, .kept, .missed, .missed, .today])

        // Monday, a pause until Wednesday: four days left to keep.
        let ahead = try [pause("2026-12-28", "2026-12-30")].days(calendar: calendar)
        let week = Recap.make(
            period: .current(.week, at: today, calendar: calendar), from: Recap.Inputs(),
            goalMinutes: 20, activeDays: everyDay, paused: ahead, calendar: calendar
        )
        #expect(WeekStrip(recap: week, activeDays: everyDay, paused: ahead, now: today, calendar: calendar).plannedDays == 4)
    }

    @Test("A paused day keeps « at least » when the streak reaches the first day shared")
    func limitedHistory() throws {
        let paused = try [pause("2026-12-25", "2026-12-25", isOver: true)].days(calendar: calendar)
        func reaches(_ paused: Set<Date>) -> Bool {
            StreakCalculator.reachesHistoryStart(
                history: history([30, 30, 0, 30, 30, 0]), goalMinutes: 20, activeDays: everyDay, paused: paused,
                today: today, readsFrom: calendar.startOfDay(-5, daysFrom: today), calendar: calendar
            )
        }
        #expect(reaches(paused))
        #expect(!reaches([]))
    }

    @Test("Never in danger while paused; the widgets and the watch say so")
    func surfaces() throws {
        let running = try pause("2026-12-28", "2026-12-30")
        #expect(StreakRisk.start(
            streak: 5, isGoalMet: false, activeDays: everyDay, pause: running, now: today, calendar: calendar
        ) == nil)
        #expect(StreakRisk.start(
            streak: 5, isGoalMet: false, activeDays: everyDay, pause: try pause("2026-12-29", "2026-12-30"), now: today, calendar: calendar
        ) != nil)

        var snapshot = WidgetSnapshot.placeholder
        snapshot.day = today
        var paused = snapshot
        paused.pause = running
        #expect(WidgetKind.drawing(changesFrom: snapshot, to: paused, today: today) == [WidgetKind.streak])
        #expect(try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(paused)).pause == running)

        let payload = WatchSyncPayload(streak: 5, minutesGoal: 20, stepsGoal: 6_000, pause: running)
        #expect(try JSONDecoder().decode(WatchSyncPayload.self, from: JSONEncoder().encode(payload)) == payload)
        let old = WatchSyncPayload(streak: 5, minutesGoal: 20, stepsGoal: 6_000)
        #expect(WatchComplicationKind.kinds(changedFrom: old, to: payload) == [WatchComplicationKind.streak])
    }

    // MARK: - « Tu étais en pause ? »

    private func gap(_ values: [Int], paused: Set<Date> = [], answered: String? = nil) throws -> StreakGap? {
        StreakGap.recent(
            history: history(values), goalMinutes: 20, activeDays: everyDay, paused: paused,
            answered: try answered.map(day), today: today, calendar: calendar
        )
    }

    @Test("Asked for a streak broken yesterday or the day before, with what a yes gives back")
    func recentGap() throws {
        #expect(try gap([30, 30, 30, 0, 0]) == StreakGap(pause: pause("2026-12-27", "2026-12-27", isOver: true), mended: 3))
        #expect(try gap([30, 30, 0, 0, 0]) == StreakGap(pause: pause("2026-12-26", "2026-12-27", isOver: true), mended: 2))
        #expect(try gap([30, 30, 0, 30, 0]) == StreakGap(pause: pause("2026-12-26", "2026-12-26", isOver: true), mended: 3))
    }

    @Test("Not asked for an older gap, a lone day, days already paused, or twice")
    func noGap() throws {
        #expect(try gap([30, 30, 0, 0, 0, 0]) == nil)
        #expect(try gap([0, 30, 0, 0]) == nil)
        #expect(try gap([30, 30, 30, 30, 0]) == nil)
        #expect(try gap([30, 30, 30, 0, 0], paused: [pause("2026-12-27", "2026-12-27")].days(calendar: calendar)) == nil)
        #expect(try gap([30, 30, 30, 0, 0], answered: "2026-12-27") == nil)
    }
}
