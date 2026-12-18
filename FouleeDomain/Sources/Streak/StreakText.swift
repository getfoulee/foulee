import Foundation

/// The streak as the widgets, the complications and the watch write it
/// (#1149). `isAtLeast` when Santé shares only part of the history and the
/// streak runs back to its first shared day (#1055): the true streak may be
/// longer, so no surface states it as exact.
nonisolated public enum StreakText {
    /// « 12 », or « 30+ ».
    public static func figure(_ days: Int, isAtLeast: Bool) -> String {
        isAtLeast ? "\(days)+" : "\(days)"
    }

    /// « 12 j », or « 30+ j ».
    public static func days(_ days: Int, isAtLeast: Bool, locale: Locale = .app) -> String {
        isAtLeast ? kitText("\(days)+ j", locale: locale) : kitText("\(days) j", locale: locale)
    }

    /// « 12 j d'affilée », or « 30+ j d'affilée ».
    public static func inARow(_ days: Int, isAtLeast: Bool, locale: Locale = .app) -> String {
        isAtLeast ? kitText("\(days)+ j d'affilée", locale: locale) : kitText("\(days) j d'affilée", locale: locale)
    }
}

/// « 12 jours d'affilée », or « Au moins 30 jours d'affilée ».
nonisolated public func spokenStreakText(days: Int, isAtLeast: Bool, locale: Locale = .app) -> String {
    isAtLeast ? kitText("Au moins \(days) jours d'affilée", locale: locale) : spokenStreakText(days: days, locale: locale)
}
