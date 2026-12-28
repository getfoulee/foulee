import FouleeDomain
import Foundation

/// How the home's day is derived: today's counters and the history, measured
/// against the goals and active days the user picked, at one instant. Pure, so
/// `TodayStore` keeps only the reading and the publishing.
nonisolated struct TodaySnapshotBuilder {
    var stepsGoal: Int
    var minutesGoal: Int
    var activeDays: Set<Weekday>
    var pauses: [StreakPause] = []
    var gapAnswered: CalendarDay?
    var walkWindowStart: DateComponents?
    var walkWindowEnd: TimeOfDay?
    /// The first day Santé shares, when only part of the history is (#1055).
    var historyStart: Date?
    /// The instant the whole screen answers for (see `TodayStore.date`).
    var now: Date

    /// The day from this pass's counters and history.
    func snapshot(metrics: HealthMetrics, history: [DailyMinutes], weather: WeatherSnapshot) -> TodaySnapshot {
        day(
            date: now,
            counters: metrics,
            history: history,
            weather: weather,
            weekMinutes: currentWeekMinutes(history: history)
        )
    }

    /// `shown` measured against new goals or active days: the ring threshold
    /// and which missed days break the streak both change, so the streaks are
    /// recomputed from `history` rather than copied. The figures, the weather
    /// and the week stay as they were read.
    func rederived(_ shown: TodaySnapshot, history: [DailyMinutes]) -> TodaySnapshot {
        day(date: shown.date, counters: counters(of: shown), history: history, weather: shown.weather, weekMinutes: shown.weekMinutes)
    }

    /// The counters a pass keeps when its metrics read failed (#1557): the
    /// ones `shown` has, when it is today's. A failed read is no new counters,
    /// not a day back at zero, so the ring does not empty and close again on
    /// the next read. `nil` when `shown` is another day's: yesterday's figures
    /// are never shown as today's.
    func keptCounters(_ shown: TodaySnapshot?) -> HealthMetrics? {
        guard let shown, Calendar.current.isDate(shown.date, inSameDayAs: now) else { return nil }
        return counters(of: shown)
    }

    private func counters(of shown: TodaySnapshot) -> HealthMetrics {
        HealthMetrics(
            steps: shown.steps,
            distanceKm: shown.distanceKm,
            activeMinutes: shown.minutes,
            activeCalories: shown.calories
        )
    }

    /// The day as the widgets were last given it (#910), so a cold launch
    /// shows figures at its first frame instead of « Connexion à Santé… »
    /// while Santé, the GPS and WeatherKit answer. Yesterday's figures read as
    /// zeros, as in the widgets; the streak stands. `nil` on the very first
    /// launch, which has nothing to show yet.
    func lastKnown(_ stored: WidgetSnapshot?) -> TodaySnapshot? {
        guard let stored else { return nil }
        return shown(stored.zeroedIfStale(today: Calendar.current.startOfDay(for: now)))
    }

    /// The last known day against the goals, the active days and the time
    /// slot of now: the user's own reach the store after its first frame.
    /// The figures and the streak stay as they were stored.
    func remeasured(lastKnown shown: TodaySnapshot) -> TodaySnapshot {
        var day = shown
        day.stepsGoal = stepsGoal
        day.minutesGoal = minutesGoal
        day.walkWindowStart = walkWindowStart
        day.walkWindowEnd = walkWindowEnd
        day.hasWalkedToday = shown.minutes >= minutesGoal
        day.isRestDay = isTodayRestDay
        day.pauses = pauses
        return day
    }

    /// The home's outline on the very first launch (#1318), drawn redacted
    /// until Santé answers instead of a lone spinner: zeros, no weather.
    var outline: TodaySnapshot { shown(.placeholder) }

    /// `day` as the home shows it before Santé has answered this launch.
    private func shown(_ day: WidgetSnapshot) -> TodaySnapshot {
        TodaySnapshot(
            date: now,
            steps: day.steps,
            stepsGoal: stepsGoal,
            minutes: day.minutes,
            minutesGoal: minutesGoal,
            distanceKm: day.distanceKm,
            calories: day.calories,
            streak: day.streak,
            bestStreak: day.streak,
            weather: TodayWeatherLoader.unavailable,
            weekMinutes: [],
            walkWindowStart: walkWindowStart,
            walkWindowEnd: walkWindowEnd,
            hasWalkedToday: day.minutes >= minutesGoal,
            // From the active days, which need no read of Santé: a rest day
            // says so at the first frame.
            isRestDay: isTodayRestDay,
            pauses: pauses,
            isLastKnown: true
        )
    }

    private func day(
        date: Date,
        counters: HealthMetrics,
        history: [DailyMinutes],
        weather: WeatherSnapshot,
        weekMinutes: [Int]
    ) -> TodaySnapshot {
        let settled = pauses.settled(history: history, goalMinutes: minutesGoal, today: now)
        let paused = settled.days()
        return TodaySnapshot(
            date: date,
            steps: counters.steps,
            stepsGoal: stepsGoal,
            minutes: counters.activeMinutes,
            minutesGoal: minutesGoal,
            distanceKm: counters.distanceKm,
            calories: counters.activeCalories,
            streak: StreakCalculator.current(
                history: history, goalMinutes: minutesGoal, activeDays: activeDays, paused: paused, today: now
            ),
            bestStreak: StreakCalculator.best(
                history: history,
                goalMinutes: minutesGoal,
                activeWeekdays: activeDays.calendarWeekdays,
                paused: paused
            ),
            streakLimit: streakLimit(history: history, paused: paused),
            weather: weather,
            weekMinutes: weekMinutes,
            walkWindowStart: walkWindowStart,
            walkWindowEnd: walkWindowEnd,
            hasWalkedToday: counters.activeMinutes >= minutesGoal,
            isRestDay: isTodayRestDay,
            pauses: settled,
            gap: StreakGap.recent(
                history: history, goalMinutes: minutesGoal, activeDays: activeDays, paused: paused, answered: gapAnswered, today: now
            )
        )
    }

    /// What `historyStart` does to the streak drawn from `history` (#1055).
    private func streakLimit(history: [DailyMinutes], paused: Set<Date>) -> StreakLimit {
        guard historyStart != nil else { return .none }
        let reaches = StreakCalculator.reachesHistoryStart(
            history: history,
            goalMinutes: minutesGoal,
            activeDays: activeDays,
            paused: paused,
            today: now,
            readsFrom: historyStart
        )
        return reaches ? .streakAndRecord : .recordOnly
    }

    /// Today isn't one of the user's active weekdays — no walk is planned.
    private var isTodayRestDay: Bool {
        let weekday = Calendar.current.component(.weekday, from: now)
        return !activeDays.calendarWeekdays.contains(weekday)
    }

    /// Minutes for Monday → Sunday of the **current** ISO week — the « Semaine »
    /// tab's minutes tile and the widgets. Days that haven't
    /// happened yet (and days missing from the history) come out as 0.
    private func currentWeekMinutes(history: [DailyMinutes]) -> [Int] {
        let calendar = Calendar.iso8601Monday
        let byDay = history.minutesByDay(calendar: calendar)
        let days = ISOWeek.days(containing: now, calendar: calendar)
        guard days.count == 7 else { return Array(repeating: 0, count: 7) }
        return days.map { byDay[$0] ?? 0 }
    }
}
