import FouleeDomain
import Foundation

/// Stable handles on the home screen's cards, for automation only.
///
/// The App Store capture target (issue #235) drives the real app from another
/// process and has to tap the streak card, the weather card and two metric
/// cards. None of them can be found by label: a card is read out by its
/// contents ("SÉRIE 34 jours Record : 41 jours"), which is exactly the text
/// the captures exist to change. The cards that *do* hold a stable label — the
/// hydration button, the profile button — are left alone. « Ta semaine »
/// reads out its rings and minutes, so it gets one too (#1313).
///
/// An identifier is inert: VoiceOver never speaks it, it is not localized, and
/// it changes nothing on screen.
///
/// Spelled here rather than at each call site so the capture target, which
/// cannot import app code, has one list to mirror.
nonisolated enum TodayAccessibility {
    static let streakCard = "today.card.streak"
    static let weatherCard = "today.card.weather"
    static let otherSport = "today.button.otherSport"
    static let weekCard = "today.card.week"
    /// The hero's main button: the capsule at the bottom says the same, and
    /// waits there unseen until the hero's has scrolled away (#1662).
    static let start = "today.button.start"
    /// The Bilan's page (#1492): the capture target tells « the sheet never
    /// opened » from « its read never finished ».
    static let recapScreen = "recap.screen"

    static func metricCard(_ metric: MetricID) -> String {
        "today.card.metric.\(metric.rawValue)"
    }
}
