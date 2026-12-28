import Foundation

/// The value the streak surfaces draw — a date, the current streak, and which
/// activity to draw: the iPhone's Série widget and the watch's complication
/// (#818).
///
/// Plain data, so it lives in the kit both widget extensions link; each one
/// declares it a `TimelineEntry` itself, which keeps WidgetKit out of the kit.
nonisolated public struct StreakEntry: Sendable {
    public let date: Date
    public let streak: Int
    /// Which figure the surface should show (issue #222). Defaulted rather
    /// than required because the watch complication draws a flame and no
    /// activity figure at all: only the iPhone widget passes it, from the
    /// app-group snapshot.
    public var activityMode: ActivityMode
    /// At least `streak` days: Santé shares only part of the history (#1149).
    public var isAtLeast: Bool
    /// False when nothing vouches for `streak` on `date`'s day
    /// (`WidgetSnapshot.knownStreak`): the surface then draws no figure and
    /// asks for the app.
    public var isKnown: Bool
    /// The evening of an active day whose goal is not met (`StreakRisk`).
    public var isAtRisk: Bool
    /// A day of a pause (#753): the streak is frozen.
    public var isPaused: Bool

    public init(
        date: Date,
        streak: Int,
        activityMode: ActivityMode = .walking,
        isAtLeast: Bool = false,
        isKnown: Bool = true,
        isAtRisk: Bool = false,
        isPaused: Bool = false
    ) {
        self.date = date
        self.streak = streak
        self.activityMode = activityMode
        self.isAtLeast = isAtLeast
        self.isKnown = isKnown
        self.isAtRisk = isAtRisk
        self.isPaused = isPaused
    }

    /// « 12 », or « 30+ ».
    public var figure: String { StreakText.figure(streak, isAtLeast: isAtLeast) }

    /// « 12 j », or « 30+ j ».
    public var daysText: String { StreakText.days(streak, isAtLeast: isAtLeast) }

    /// « 12 j d'affilée », « 30+ j d'affilée », « 12 j · en pause », or « 12 j · à
    /// sauver ».
    public var inARowText: String {
        if isPaused { return kitText("\(daysText) · en pause") }
        return isAtRisk ? kitText("\(daysText) · à sauver") : StreakText.inARow(streak, isAtLeast: isAtLeast)
    }

    /// « 12 jours d'affilée », « Au moins 30 jours d'affilée », and « , à
    /// sauver ce soir » after either on an evening it is in danger, « , en
    /// pause » on a paused day.
    public var spokenText: String {
        let spoken = spokenStreakText(days: streak, isAtLeast: isAtLeast)
        if isPaused { return kitText("\(spoken), en pause") }
        return isAtRisk ? kitText("\(spoken), à sauver ce soir") : spoken
    }

    public static let placeholder = StreakEntry(date: .now, streak: 0)
}
