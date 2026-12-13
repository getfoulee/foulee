import Foundation

/// What the iPhone's end-of-session screen says of a session it recorded
/// (#1018): the sport's own figures, as the detail and the notification say
/// them (ADR 0027), never « 0 pas · 0,00 km » under a strength session.
nonisolated public extension SessionRecord {
    /// « Marche terminée », « Séance de renfo terminée »: every sport's noun is
    /// feminine (`SportDescriptor.noun`).
    var finishedTitle: String {
        let noun = activity.sport.descriptor.noun
        let capitalized = noun.prefix(1).uppercased() + noun.dropFirst()
        return kitText("\(capitalized) terminée")
    }

    /// The session as Santé will hold it, for `SessionFigures`.
    var summary: WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: startedAt,
            endedAt: endedAt ?? startedAt.addingTimeInterval(elapsed),
            durationSeconds: elapsed,
            distanceKm: distanceKm,
            activeCalories: estimatedCalories,
            steps: steps,
            elevationMeters: elevationGainMeters,
            descentMeters: elevationLossMeters,
            sourceName: "",
            activity: RecordedActivity(sport: activity.sport)
        )
    }

    /// Up to four figures, the ones the sport measures: « 3,2 km · 9:30 /km ·
    /// ↑ 42 m · 4 321 pas » for a walk, the calories for a session that
    /// measures nothing else. The descent and the top speed are left to the
    /// detail.
    func finishedFigures(locale: Locale = .app) -> [SessionFigure] {
        let left: Set<SessionFigure.Kind> = [.descent, .maxSpeed]
        return Array(SessionFigures.figures(of: summary, locale: locale).filter { !left.contains($0.kind) }.prefix(4))
    }
}
