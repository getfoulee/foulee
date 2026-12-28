import FouleeDomain
import Foundation

/// Everything the Today screen renders in one value: today's metrics, the
/// goals they're measured against, the streak, the midday weather and the
/// current week's minutes. `TodayStore` builds it from HealthKit + WeatherKit.
nonisolated struct TodaySnapshot: Equatable {
    var date: Date
    var steps: Int
    var stepsGoal: Int
    var minutes: Int
    var minutesGoal: Int
    var distanceKm: Double
    var calories: Int
    var streak: Int
    var bestStreak: Int
    /// What a history opened only in part does to the streak (#1055).
    var streakLimit = StreakLimit.none
    var weather: WeatherSnapshot
    var weekMinutes: [Int]
    /// The start of the time slot, `nil` without one (#931): the hero then
    /// speaks of the day's goal and the weather is the current one.
    var walkWindowStart: DateComponents?
    /// The end of the time slot: « C'est l'heure de bouger » stops there.
    var walkWindowEnd: TimeOfDay?
    var hasWalkedToday: Bool
    /// True when today isn't one of the user's active days — no walk planned,
    /// so the hero shows a rest state instead of the window countdown.
    var isRestDay: Bool = false
    /// The pauses of the streak as the history leaves them (#753).
    var pauses: [StreakPause] = []
    /// The streak just broke: the home asks whether it was a pause.
    var gap: StreakGap?
    /// Drawn from what the widgets were last given, before Santé has answered
    /// this launch (#910): the figures of the last pass, the week still to read.
    var isLastKnown = false
}

// nonisolated: built inside `WeatherClient`'s `@Sendable` closures, off the main actor.
nonisolated struct WeatherSnapshot: Equatable {
    var temperatureCelsius: Int
    var condition: String
    var advice: String
    /// Picks the symbol beside the condition (#1310); `nil` without a forecast.
    var sky: WeatherSky?
    /// The start of the time slot when the forecast is for that hour, `nil`
    /// when it is the current weather: no slot (#931), or one already begun.
    /// What the header and the sheet name the forecast by.
    var slotStart: DateComponents?

    /// Whether real WeatherKit data is present (vs the "—" placeholder used
    /// when location isn't authorised). Drives the Apple Weather attribution.
    var isAvailable: Bool { condition != "—" }
}

nonisolated extension TodaySnapshot {
    /// The pause under way or about to start.
    var pause: StreakPause? { pauses.current(at: date) }

    /// Today is a paused day, its goal not reached.
    var isPaused: Bool { !hasWalkedToday && pause?.covers(date) == true }

    /// The window in minutes after midnight, for « Ta journée » (#1216).
    var walkWindowMinutes: Int? {
        walkWindowStart.flatMap { start in start.hour.map { $0 * 60 + (start.minute ?? 0) } }
    }

    /// Where `now` stands against the time slot, `nil` without one. A slot
    /// with no known end is over as soon as it has begun.
    func slotMoment(at now: Date) -> SlotMoment? {
        SlotMoment(startMinutes: walkWindowMinutes, end: walkWindowEnd, now: now)
    }

    /// « 8° · Ensoleillé », as the home's top card says it; `nil` without one.
    var weatherText: String? {
        weather.isAvailable ? "\(TemperatureText.figure(celsius: weather.temperatureCelsius)) · \(weather.condition)" : nil
    }

    /// A rest day the user moved anyway: the hero greets it rather than
    /// « profite de ta pause » beside a full ring (#1083).
    var movedOnRestDay: Bool {
        isRestDay && (minutes > 0 || (stepsGoal > 0 && steps >= stepsGoal))
    }
}

/// The streak against a Santé history opened only in part (#1055).
nonisolated enum StreakLimit: Equatable {
    /// The whole history: the streak and the record are exact.
    case none
    /// Older days are hidden: the record is the best of what Santé shares.
    case recordOnly
    /// The streak runs back to the first shared day: at least that long.
    case streakAndRecord

    var isAtLeast: Bool { self == .streakAndRecord }
}
