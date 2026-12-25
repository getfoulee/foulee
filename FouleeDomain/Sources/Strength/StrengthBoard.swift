import Foundation

/// A strength session's « Séance » page (#1229, maquette
/// `docs/design/seance-montre`, « Renfo »): the same shape as every sport, its
/// phases kept — the wait, the set, the rest — each with a header and two
/// figures at the top.
nonisolated public struct StrengthBoard: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// Waiting for « Commencer la série ».
        case waiting
        /// The set under way, timed from `since`.
        case set(since: Date)
        /// The rest, counting down to `until`.
        case rest(until: Date)
        /// A free session's set just done, waiting for « Repos » or « Autre
        /// exercice » (#981).
        case choice
    }

    public var phase: Phase
    /// « RENFO · SÉRIE 3/4 », « SÉRIE 3 · SQUAT », « REPOS ».
    public var header: String
    /// The exercise while waiting; the set's clock or the rest's countdown
    /// otherwise, which the screen draws.
    public var exercise: String?
    /// Under the left figure: « exercice », « série en cours », « avant la
    /// série 4 ».
    public var leadingCaption: String
    /// The objective, or the set done during a rest: « 10 × 40 ».
    public var target: String
    /// « kg visés », « répétitions visées », « fait ».
    public var targetCaption: String
    /// « La dernière fois : 10 × 37,5 kg » while waiting (#997).
    public var lastTime: String?
}

nonisolated public extension StrengthStatus {
    /// The board of this phase of the session.
    func board(locale: Locale = .app) -> StrengthBoard {
        let next = sets + 1
        let target = Self.figure(reps: planned?.reps ?? reps, loadKilograms: planned?.loadKilograms ?? loadKilograms, locale: locale)
        let exercise = plannedExerciseName ?? exerciseName
        if awaitsChoice {
            let done = Self.figure(reps: doneReps, loadKilograms: doneLoadKilograms, locale: locale)
            return StrengthBoard(
                phase: .choice,
                header: kitText("Série \(sets) terminée", locale: locale),
                exercise: exercise ?? kitText("Série \(sets)", locale: locale),
                leadingCaption: kitText("exercice", locale: locale),
                target: done.value,
                targetCaption: kitText("fait", locale: locale)
            )
        }
        if let restUntil {
            let done = Self.figure(reps: doneReps, loadKilograms: doneLoadKilograms, locale: locale)
            return StrengthBoard(
                phase: .rest(until: restUntil),
                header: kitText("Repos", locale: locale),
                leadingCaption: kitText("avant la série \(next)", locale: locale),
                target: done.value,
                targetCaption: kitText("fait", locale: locale)
            )
        }
        if let setStartedAt {
            let name = exercise.map { " · \($0)" } ?? ""
            return StrengthBoard(
                phase: .set(since: setStartedAt),
                header: kitText("Série \(next)", locale: locale) + name,
                leadingCaption: kitText("série en cours", locale: locale),
                target: target.value,
                targetCaption: target.caption
            )
        }
        let count = planned.map { "\($0.number)/\($0.ofSets)" } ?? "\(next)"
        return StrengthBoard(
            phase: .waiting,
            header: "\(SessionActivity.strength.label) · " + kitText("série \(count)", locale: locale),
            exercise: exercise ?? kitText("Série \(next)", locale: locale),
            leadingCaption: kitText("exercice", locale: locale),
            target: target.value,
            targetCaption: target.caption,
            lastTime: lastTime
        )
    }

    /// « 10 × 40 » over « kg visés », « 12 » over « répétitions visées »,
    /// « 40 » over « kg visés »; « — » when nothing is set. In pounds:
    /// « 10 × 88 » over « lb visés ».
    private static func figure(reps: Int?, loadKilograms: Double?, locale: Locale) -> (value: String, caption: String) {
        let unit = UnitSystem(locale: locale).load
        let load = loadKilograms.map {
            unit.stated(kilograms: $0).formatted(.number.precision(.fractionLength(0...1)).locale(locale))
        }
        let caption = kitText("\(unit.symbol) visés", locale: locale)
        return switch (reps, load) {
        case (let reps?, let load?): ("\(reps)\u{00A0}×\u{00A0}\(load)", caption)
        case (let reps?, nil): ("\(reps)", kitText("répétitions visées", locale: locale))
        case (nil, let load?): (load, caption)
        case (nil, nil): ("—", kitText("objectif", locale: locale))
        }
    }
}

nonisolated public extension WatchWorkoutMetrics {
    /// How far the heart rate has come down since the set ended, during a rest
    /// (#1229): « −28 bpm » under the curve. `nil` outside a rest, or before
    /// it has come down.
    var restRecovery: Int? {
        guard let strength, let restUntil = strength.restUntil, let heartRate else { return nil }
        let setEnded = strength.restSince ?? restUntil.addingTimeInterval(-strength.rest.seconds)
        guard let atEnd = heartRateTrace.last(where: { $0.date <= setEnded }) ?? heartRateTrace.first else { return nil }
        let drop = atEnd.bpm - heartRate
        return drop > 0 ? drop : nil
    }
}
