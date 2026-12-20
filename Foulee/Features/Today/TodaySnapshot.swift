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
    var hasWalkedToday: Bool
    /// True when today isn't one of the user's active days — no walk planned,
    /// so the hero shows a rest state instead of the window countdown.
    var isRestDay: Bool = false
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

    /// Whether real WeatherKit data is present (vs the "—" placeholder used
    /// when location isn't authorised). Drives the Apple Weather attribution.
    var isAvailable: Bool { condition != "—" }
}

nonisolated extension TodaySnapshot {
    /// The window in minutes after midnight, for « Ta journée » (#1216).
    var walkWindowMinutes: Int? {
        walkWindowStart.flatMap { start in start.hour.map { $0 * 60 + (start.minute ?? 0) } }
    }

    /// « 8° · Ensoleillé », as the home's top card says it; `nil` without one.
    var weatherText: String? {
        weather.isAvailable ? "\(TemperatureText.figure(celsius: weather.temperatureCelsius)) · \(weather.condition)" : nil
    }

    /// The steps ring is full but the day does not count yet: the streak counts
    /// the activity minutes, so the hero says what is left for it (#1083).
    var stepsMetMinutesLeft: Bool {
        !hasWalkedToday && stepsGoal > 0 && steps >= stepsGoal && minutes < minutesGoal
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
