import Foundation
import Testing
@testable import FouleeDomain

/// The hydration reminders kept pending: today's after a glass, and the grid
/// of the following days, which starts again at the window's first hour.
@Suite("Hydration reminder plan")
struct HydrationReminderPlanTests {
    private typealias Plan = HydrationReminderPlan

    private func time(_ hour: Int, _ minute: Int = 0) -> TimeOfDay {
        TimeOfDay(hour: hour, minute: minute)
    }

    /// Every 2 h from 9:00 to 21:00, the default settings.
    private func plan(lastDrink: TimeOfDay?, now: TimeOfDay, intervalMinutes: Int = 120) -> Plan {
        Plan.make(start: time(9), end: time(21), intervalMinutes: intervalMinutes, lastDrink: lastDrink, now: now)
    }

    private var everyTwoHours: [TimeOfDay] {
        [9, 11, 13, 15, 17, 19, 21].map { time($0) }
    }

    /// What `plan`, made at `now`, fires `day` days later (0 is the day it
    /// was made on), in the order of the clock.
    private func fired(by plan: Plan, onDay day: Int, madeAt now: TimeOfDay) -> [TimeOfDay] {
        plan.requests
            .filter { request in
                switch request.recurrence {
                case .daily: day > 0 || request.time > now
                case .weekly(let days): day > 0 && day % 7 == days
                case .once(let days): day == days && (day > 0 || request.time > now)
                }
            }
            .map(\.time)
            .sorted()
    }

    // MARK: - Grid

    @Test("Every two hours from nine to nine")
    func everyTwoHoursFromNineToNine() {
        #expect(Plan.grid(start: time(9), end: time(21), intervalMinutes: 120) == everyTwoHours)
    }

    @Test("The grid keeps the end when it lands on it and stops before overshooting it")
    func gridEnd() {
        let onEnd = Plan.grid(start: time(10), end: time(11), intervalMinutes: 30)
        #expect(onEnd.map(\.rawMinutes) == [600, 630, 660])
        let short = Plan.grid(start: time(10), end: time(11, 40), intervalMinutes: 60)
        #expect(short.map(\.rawMinutes) == [600, 660])
        #expect(Plan.grid(start: time(9), end: time(9), intervalMinutes: 60) == [time(9)])
    }

    @Test("No grid for an interval of zero or a window that ends before it starts")
    func degenerateGrid() {
        #expect(Plan.grid(start: time(9), end: time(21), intervalMinutes: 0).isEmpty)
        #expect(Plan.grid(start: time(21), end: time(9), intervalMinutes: 60).isEmpty)
        #expect(Plan.make(start: time(21), end: time(9), intervalMinutes: 60, lastDrink: nil, now: time(12)).requests.isEmpty)
    }

    // MARK: - Without a glass

    @Test("Without a glass today, the grid repeats every day")
    func noDrink() {
        let plan = plan(lastDrink: nil, now: time(14, 10))
        #expect(plan.requests == everyTwoHours.map { Plan.Request(time: $0, recurrence: .daily) })
    }

    @Test("A glass more than an interval before the window changes nothing")
    func earlyDrink() {
        let plan = plan(lastDrink: time(6), now: time(6))
        #expect(plan.requests == everyTwoHours.map { Plan.Request(time: $0, recurrence: .daily) })
    }

    // MARK: - After a glass

    @Test("A glass at 14:10 moves today's reminders and leaves the next days their grid")
    func glassInTheAfternoon() {
        let now = time(14, 10)
        let plan = plan(lastDrink: now, now: now)

        #expect(fired(by: plan, onDay: 0, madeAt: now) == [time(16, 10), time(18, 10), time(20, 10)])
        // The next day starts at 9:00, not at 16:10, and so does every day
        // of the week that follows.
        for day in 1...6 {
            #expect(fired(by: plan, onDay: day, madeAt: now) == everyTwoHours, "day \(day)")
        }
        #expect(plan.requests.count == 30)
        #expect(plan.requests.filter { $0.recurrence == .daily }.map(\.time) == [time(9), time(11), time(13)])
    }

    @Test("A glass at 10:57 puts the next reminder at 12:57, not at 11:00")
    func nextReminderAFullIntervalLater() {
        let now = time(10, 57)
        let plan = plan(lastDrink: now, now: now)
        #expect(fired(by: plan, onDay: 0, madeAt: now).map(\.rawMinutes) == [777, 897, 1_017, 1_137, 1_257])
        #expect(fired(by: plan, onDay: 1, madeAt: now) == everyTwoHours)
    }

    @Test("A glass so late that the next reminder leaves the window: none today, the grid tomorrow")
    func lateDrink() {
        let now = time(20, 30)
        let plan = plan(lastDrink: now, now: now)
        #expect(fired(by: plan, onDay: 0, madeAt: now).isEmpty)
        #expect(fired(by: plan, onDay: 1, madeAt: now) == everyTwoHours)
    }

    @Test("A reminder that lands on the window's end is kept")
    func anchorOnEnd() {
        let now = time(19)
        let plan = plan(lastDrink: now, now: now)
        #expect(fired(by: plan, onDay: 0, madeAt: now) == [time(21)])
        // 21:00 is the grid's own hour: one daily repeat serves today and
        // the next days.
        #expect(plan.requests.contains(Plan.Request(time: time(21), recurrence: .daily)))
        #expect(fired(by: plan, onDay: 1, madeAt: now) == everyTwoHours)
    }

    @Test("Made again later in the day, the plan drops the reminders already gone")
    func madeLater() {
        let now = time(17)
        let plan = plan(lastDrink: time(14, 10), now: now)
        #expect(fired(by: plan, onDay: 0, madeAt: now) == [time(18, 10), time(20, 10)])
        #expect(!plan.requests.contains { $0.time == time(16, 10) })
        #expect(fired(by: plan, onDay: 1, madeAt: now) == everyTwoHours)
    }

    // MARK: - Budget

    @Test("Too many hours to repeat weekly: they are dated for the days that fit")
    func datedWhenWeeklyDoesNotFit() {
        // Every hour: 13 hours. A glass at 9:30 leaves 12 of them to start
        // tomorrow, 72 weekly requests where 36 are left.
        let now = time(9, 30)
        let plan = plan(lastDrink: now, now: now, intervalMinutes: 60)
        #expect(plan.requests.count <= Plan.budget)
        #expect(fired(by: plan, onDay: 0, madeAt: now).first == time(10, 30))
        let grid = Plan.grid(start: time(9), end: time(21), intervalMinutes: 60)
        #expect(fired(by: plan, onDay: 1, madeAt: now) == grid)
        #expect(fired(by: plan, onDay: 2, madeAt: now) == grid)
        #expect(!plan.requests.contains { if case .weekly = $0.recurrence { true } else { false } })
    }

    @Test("A short interval keeps the grid's hours today and skips the one after the glass")
    func shortInterval() {
        // Every 20 min: 37 hours. Shifted, today and tomorrow alone would
        // take 72 requests.
        let now = time(9, 5)
        let plan = plan(lastDrink: now, now: now, intervalMinutes: 20)
        let grid = Plan.grid(start: time(9), end: time(21), intervalMinutes: 20)
        #expect(plan.requests.count <= Plan.budget)
        // 9:20 comes 15 min after the glass: skipped today, back tomorrow.
        #expect(fired(by: plan, onDay: 0, madeAt: now) == Array(grid.dropFirst(2)))
        #expect(fired(by: plan, onDay: 1, madeAt: now) == grid)
    }

    @Test("A grid longer than the budget loses its last hours")
    func longGrid() {
        let plan = Plan.make(start: time(0), end: time(23, 59), intervalMinutes: 20, lastDrink: nil, now: time(12))
        #expect(plan.requests.count == Plan.budget)
        #expect(plan.requests.first?.time == time(0))
    }

    @Test("Whatever the settings and the glass: under the budget, no reminder too soon, the grid tomorrow")
    func everySetting() {
        let windows = [(time(9), time(21)), (time(6), time(23)), (time(0), time(23, 59)), (time(12), time(13))]
        for (start, end) in windows {
            for interval in stride(from: 20, through: 240, by: 10) {
                let grid = Array(Plan.grid(start: start, end: end, intervalMinutes: interval).prefix(Plan.budget))
                for drink in stride(from: 0, to: 24 * 60, by: 47) {
                    let now = TimeOfDay(rawMinutes: drink)
                    let plan = Plan.make(start: start, end: end, intervalMinutes: interval, lastDrink: now, now: now)
                    let context = Comment(rawValue: "\(start.rawMinutes)-\(end.rawMinutes) every \(interval), glass at \(drink)")
                    #expect(plan.requests.count <= Plan.budget, context)
                    #expect(Set(plan.requests.map(\.identifier)).count == plan.requests.count, context)
                    let today = fired(by: plan, onDay: 0, madeAt: now)
                    #expect(today.allSatisfy { $0.rawMinutes >= drink + interval }, context)
                    #expect(fired(by: plan, onDay: 1, madeAt: now) == grid, context)
                }
            }
        }
    }

    // MARK: - Triggers

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    @Test("A request's trigger: every day, every week on its weekday, or once on its day")
    func triggers() throws {
        // Tuesday 2026-12-29.
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 14, minute: 10)))
        let hour = time(16, 10)

        let daily = Plan.Request(time: hour, recurrence: .daily)
        #expect(daily.repeats)
        #expect(daily.dateComponents(today: today, calendar: calendar) == DateComponents(hour: 16, minute: 10))

        // Three days later is a Friday, the sixth day of the week.
        let weekly = Plan.Request(time: hour, recurrence: .weekly(daysFromToday: 3))
        #expect(weekly.repeats)
        #expect(weekly.dateComponents(today: today, calendar: calendar) == DateComponents(hour: 16, minute: 10, weekday: 6))

        let once = Plan.Request(time: hour, recurrence: .once(daysFromToday: 0))
        #expect(!once.repeats)
        #expect(once.dateComponents(today: today, calendar: calendar)
            == DateComponents(year: 2026, month: 12, day: 29, hour: 16, minute: 10))
        // Over the year's end.
        let later = Plan.Request(time: hour, recurrence: .once(daysFromToday: 3))
        #expect(later.dateComponents(today: today, calendar: calendar)
            == DateComponents(year: 2027, month: 1, day: 1, hour: 16, minute: 10))
    }

    @Test("Every request is removed with the reminders' prefix, the daily one keeps the hour as its name")
    func identifiers() {
        let now = time(14, 10)
        let plan = plan(lastDrink: now, now: now)
        #expect(plan.requests.allSatisfy { $0.identifier.hasPrefix(HydrationNotification.reminderPrefix) })
        #expect(Set(plan.requests.map(\.identifier)).count == plan.requests.count)
        #expect(Plan.Request(time: time(9), recurrence: .daily).identifier == "foulee.hydration.reminder.540")
    }
}
