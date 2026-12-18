import Foundation

/// What a session says aloud besides the kilometres (#1143): its pause, its
/// resume and each interval step. Written for the ear: durations in words,
/// never « 1 min 30 ».
nonisolated public enum SpokenCue {
    /// « Séance en pause ».
    public static func paused(locale: Locale = .app) -> String {
        kitText("Séance en pause", locale: locale)
    }

    /// « Reprise ».
    public static func resumed(locale: Locale = .app) -> String {
        kitText("Reprise", locale: locale)
    }

    /// « Batterie faible : ta sortie s'arrêtera à 5 % » (#1332), « ta séance »
    /// in a gym or a pool. The wrist shows the same words.
    public static func lowBattery(isOuting: Bool, locale: Locale = .app) -> String {
        let level = BatteryReading.criticalLevel.formatted(.percent.precision(.fractionLength(0)).locale(locale))
        return isOuting
            ? kitText("Batterie faible : ta sortie s'arrêtera à \(level)", locale: locale)
            : kitText("Batterie faible : ta séance s'arrêtera à \(level)", locale: locale)
    }
}

nonisolated public extension IntervalStep {
    /// « Effort, 1 minute et 30 secondes », « Récup, 400 m », « Retour au
    /// calme » for an open step, which ends on « Suivant ».
    func announcement(locale: Locale = .app) -> String {
        let name = kind.label(locale: locale)
        switch goal {
        case .time(let seconds):
            return kitText("\(name), \(spokenDurationText(seconds: seconds, locale: locale))", locale: locale)
        case .distance:
            return kitText("\(name), \(goal.label(locale: locale))", locale: locale)
        case .open:
            return name
        }
    }
}
