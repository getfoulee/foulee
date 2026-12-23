import Foundation

// Figures as VoiceOver says them (issue #600), shared by the watch, its
// complications and the iPhone's widgets (issue #601). The written forms are read symbol by symbol: « 0,9 / 2 L »
// as « 0,9 barre oblique 2 L », « 12 j » as « 12 j », « bpm » letter by letter.

/// « 0,9 litre sur 2,0 litres » — the water drunk against the day's goal,
/// each unit agreeing with its number (#1474).
nonisolated public func spokenHydrationText(intakeML: Int, goalML: Int, locale: Locale = .app) -> String {
    kitText("\(spokenLitresText(intakeML, locale: locale)) sur \(spokenLitresText(goalML, locale: locale))", locale: locale)
}

/// « 12 jours d'affilée ».
nonisolated public func spokenStreakText(days: Int, locale: Locale = .app) -> String {
    kitText("\(days) jours d'affilée", locale: locale)
}

/// « 128 battements par minute », or « Fréquence cardiaque indisponible »
/// before the first reading — a bare « — » is read « tiret ».
nonisolated func spokenHeartRateText(_ beatsPerMinute: Int?, locale: Locale = .app) -> String {
    guard let beatsPerMinute else { return kitText("Fréquence cardiaque indisponible", locale: locale) }
    return kitText("\(beatsPerMinute) battements par minute", locale: locale)
}

/// « 250 millilitres » — a glass on the widgets' « J'ai bu » button
/// (issue #601), whose « +250 » is read « plus 250 ».
nonisolated public func spokenMillilitresText(_ millilitres: Int, locale: Locale = .app) -> String {
    Measurement(value: Double(millilitres), unit: UnitVolume.milliliters)
        .formatted(.measurement(width: .wide, usage: .asProvided).locale(locale))
}

/// « 1,5 litre », « 2,0 litres » (#1474): Foundation's own units agree
/// with the number, which a catalog key with a decimal argument cannot do.
/// The same rounding as `litres(_:)`, so the words match the figure drawn.
nonisolated public func spokenLitresText(_ millilitres: Int, locale: Locale = .app) -> String {
    Measurement(value: Double(millilitres) / 1_000, unit: UnitVolume.liters).formatted(
        .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)))
            .locale(locale)
    )
}

/// « 8 240 pas sur 10 000 pas, 32 minutes sur 30 minutes » — the day's two
/// goals, which the iPhone's Today widget draws as bare rings (issue #601);
/// without `goals`, « 8 240 pas, 32 minutes ».
nonisolated public func spokenDayText(
    steps: Int,
    minutes: Int,
    goals: (steps: Int, minutes: Int)? = nil,
    locale: Locale = .app
) -> String {
    let figures = [(MetricID.steps, steps, goals?.steps), (MetricID.minutes, minutes, goals?.minutes)]
    return figures.map { metric, value, goal in
        goal.map { metric.spokenText(Double(value), goal: Double($0), locale: locale) }
            ?? metric.spokenText(Double(value), locale: locale)
    }
    .joined(separator: ", ")
}

/// « Objectif de 30 minutes » — the session's goal, which the Live Activity
/// draws as a ring around a bare percentage (issue #601).
nonisolated func spokenGoalText(minutes: Int, locale: Locale = .app) -> String {
    kitText("Objectif de \(spokenDurationText(minutes: minutes, locale: locale))", locale: locale)
}

/// « 12 jours d'affilée. Aujourd'hui, 8 240 pas sur 10 000 pas, 32 minutes sur
/// 30 minutes. » — what Siri answers to « Où j'en suis aujourd'hui »
/// (issue #605), from the snapshot the widgets read.
nonisolated public func spokenTodayStatusText(_ snapshot: WidgetSnapshot, locale: Locale = .app) -> String {
    let streak = snapshot.streak > 0
        ? spokenStreakText(days: snapshot.streak, locale: locale)
        : kitText("Pas encore de jour d'affilée", locale: locale)
    let day = spokenDayText(
        steps: snapshot.steps,
        minutes: snapshot.minutes,
        goals: (snapshot.stepsGoal, snapshot.minutesGoal),
        locale: locale
    )
    return kitText("\(streak). Aujourd'hui, \(day).", locale: locale)
}
