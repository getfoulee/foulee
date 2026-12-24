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

    public init(
        date: Date,
        streak: Int,
        activityMode: ActivityMode = .walking,
        isAtLeast: Bool = false,
        isKnown: Bool = true
    ) {
        self.date = date
        self.streak = streak
        self.activityMode = activityMode
        self.isAtLeast = isAtLeast
        self.isKnown = isKnown
    }

    /// « 12 », or « 30+ ».
    public var figure: String { StreakText.figure(streak, isAtLeast: isAtLeast) }

    /// « 12 j », or « 30+ j ».
    public var daysText: String { StreakText.days(streak, isAtLeast: isAtLeast) }

    /// « 12 j d'affilée », or « 30+ j d'affilée ».
    public var inARowText: String { StreakText.inARow(streak, isAtLeast: isAtLeast) }

    /// « 12 jours d'affilée », or « Au moins 30 jours d'affilée ».
    public var spokenText: String { spokenStreakText(days: streak, isAtLeast: isAtLeast) }

    public static let placeholder = StreakEntry(date: .now, streak: 0)
}
