#if DEBUG
import Foundation

/// The Foundation-only half of the capture seed — the half the **watch** target
/// shares, from FouleeDomain (issues #235, #239, #818).
///
/// The split exists for one reason. The watch's capture mode has to show the
/// same day as the phone's: a 34-day streak on the phone board and another
/// number on the wrist board, in the same App Store listing, is exactly what a
/// reviewer notices. Reusing the numbers means compiling the file that holds
/// them in the module both apps link, which names no phone type. So everything
/// here is `Foundation` and arithmetic.
///
/// Anything that mentions a model type (`HealthMetrics`, `UserPreferences`,
/// `WeatherSnapshot`, the seeded history and its series) stays in
/// `ScreenshotSeed.swift` / `ScreenshotSeed+History.swift`, which only the phone
/// target compiles. Those files extend this enum, so `ScreenshotSeed` reads as
/// one type on the phone whatever the file boundary.
///
/// Nothing here reads the wall clock: every value is a constant or a pure
/// function of a day offset counted from `instant`.
///
/// nonisolated: the dependency doubles read it from `@Sendable` closures.
nonisolated public enum ScreenshotSeed {
    /// Thursday 14 May 2026, 14:35 — an ordinary active weekday, mid-afternoon,
    /// after the walk window has closed, so the hero card shows the finished
    /// state ("Sortie terminée") rather than a countdown.
    ///
    /// Built from wall-clock components in `Calendar.current` rather than from
    /// an absolute timestamp: what has to be reproducible is the *displayed*
    /// date, and a fixed timestamp would render as a different day and hour on
    /// a machine in another time zone.
    public static let instant: Date = {
        let components = DateComponents(year: 2026, month: 5, day: 14, hour: 14, minute: 35)
        return Calendar.current.date(from: components) ?? Date(timeIntervalSince1970: 1_778_855_700)
    }()

    public static var calendar: Calendar { .current }

    /// Start of the seeded day — the anchor every generated series counts back
    /// from.
    public static var today: Date { calendar.startOfDay(for: instant) }

    /// `offset` days before the seeded today (0 = today).
    public static func day(offset: Int) -> Date {
        calendar.date(byAdding: .day, value: -offset, to: today) ?? today
    }

    // MARK: - Goals

    public static let stepsGoal = 10_000
    public static let minutesGoal = 30
    public static let hydrationGoalML = DailyGoals.Defaults.waterML
    public static let hydrationGlassML = DailyGoals.Defaults.glassML

    // MARK: - Today

    /// Today's step count. Below the goal on purpose: the day is still running
    /// at 14:35, and a ring already full on every count reads as a mock-up.
    public static let todaySteps = 8_240

    /// Today's active minutes — 42 against a 30 min goal, hence "Fait". Also the
    /// first entry of the seeded history's pinned week, so the number on the
    /// watch home is the number the phone's charts and résumé draw.
    public static let todayMinutes = 42

    /// 6,1 km — the steps above through the one step→metres conversion, not a
    /// second number.
    public static var todayDistanceKm: Double { distanceKm(steps: todaySteps) }

    public static var todayCalories: Int { calories(minutes: todayMinutes) }

    /// 1,5 L of a 2 L goal — six glasses, a visibly unfinished ring, and a
    /// reason for the "J'ai bu" button to still be worth tapping.
    public static let waterML = 1_500

    // MARK: - Streak

    /// What the seeded history is *built* to produce. These two are not
    /// injected anywhere on the phone: `StreakCalculator` derives them from the
    /// seeded days, and `ScreenshotSeedTests` asserts it does. The watch has no
    /// history to derive from — it shows the streak the phone synced — so its
    /// capture mode reads `currentStreak` directly, which is what makes the two
    /// boards agree.
    public static let currentStreak = 34
    public static let bestStreak = 41

    // MARK: - Conversions

    /// Metres per step — the one conversion tying the steps series to the
    /// distance series, so 8 240 pas really is 6,1 km.
    private static let metresPerStep = 0.74

    public static func distanceKm(steps: Int) -> Double {
        Double(steps) * metresPerStep / 1_000
    }

    /// The seeded day's energy, split so the two halves can be named. The base
    /// is the resting share a day carries whatever it does; only the marginal
    /// rate belongs to the minutes actually moved — which is why a *session*
    /// costs `kcalPerActiveMinute` per minute and not the day's average.
    private static let baseCalories = 140.0
    private static let kcalPerActiveMinute = 5.85

    public static func calories(minutes: Int) -> Int {
        Int((baseCalories + Double(minutes) * kcalPerActiveMinute).rounded())
    }

    // MARK: - Session in progress

    /// What the session-in-progress captures show, on both devices: 18 min 24 s
    /// of a 30 min goal (a 61 % ring), 2 480 steps, 1,83 km, 24 m of climb.
    ///
    /// On the phone `sessionElapsed` is not a number the session screen is told
    /// — it is the offset `ScreenshotClock` is advanced to when the pedometer
    /// double emits, so `ActiveSessionStore` computes it exactly as it does in
    /// production. On the watch it is the elapsed time of the seeded metrics,
    /// because the live workout has no clock of its own to move.
    public static let sessionElapsed: TimeInterval = 18 * 60 + 24
    public static let sessionSteps = 2_480
    public static let sessionDistanceMeters = 1_830.0
    public static let sessionElevationMeters = 24.0

    /// Watch-only: the live session screen shows a calorie count and a heart
    /// rate the phone's has no sensor for. Kept beside the rest of the session
    /// numbers rather than in the watch folder — one place holds a session.
    ///
    /// It does **not** match the phone board's `99 kcal` for the same walk, and
    /// that is the honest answer rather than an oversight: the phone has no
    /// energy sensor, so `SessionRecord.estimatedCalories` multiplies steps by
    /// `SessionActivity.kcalPerStep`, while a watch-recorded session carries
    /// measured energy — which is exactly why `WorkoutSummary` prefers the
    /// watch's number over the phone's estimate when both exist.
    ///
    /// What it must be is *derivable*, and this is where the previous value of
    /// 136 was wrong: it was defended by "7,4 kcal per active minute", a rate
    /// that appears nowhere in this file. The seeded day's marginal rate is
    /// `kcalPerActiveMinute`, so 18,4 minutes of it is 108 kcal.
    /// `ScreenshotSeedTests` pins both this and the phone's estimate.
    public static var sessionCalories: Int {
        Int((sessionElapsed / 60 * kcalPerActiveMinute).rounded())
    }

    public static let sessionHeartRate = 118
}
#endif
