import Foundation

/// What a session Foulée records *is* — the write-side counterpart of
/// `WorkoutActivityFilter` (which is read-side, and deliberately wider).
///
/// The sports Foulée records, never « both »: `ActivityMode.both` is a
/// preference about the app's scope, never a property of a session in flight.
/// Every session that reaches HealthKit is one sport, and Santé keeps that
/// stamp forever —
/// issue #223 exists because until now the stamp was the literal `.walking`,
/// for every session the app has ever written, run or walk. That past is not
/// fixable retroactively: `HKWorkout` is immutable and Foulée cannot rewrite
/// samples it already saved.
///
/// In FouleeDomain, shared with the watch: the watch writes its own
/// workouts and needs the same vocabulary.
nonisolated public enum SessionActivity: String, Codable, Sendable, CaseIterable {
    case walking
    case running
    case hiking
    case trailRunning
    case strength
    case hiit
    case yoga
    case rowing
    case elliptical
    case indoorRunning
    case cycling
    case indoorCycling
    case poolSwimming
    case openWaterSwimming
    case triathlon
    case downhillSkiing
    case crossCountrySkiing
    case snowboarding

    /// The sport this session records. Same raw value, so the two stay
    /// interchangeable on disk and on the wire (#720).
    public var sport: SportID {
        switch self {
        case .walking: .walking
        case .running: .running
        case .hiking: .hiking
        case .trailRunning: .trailRunning
        case .strength: .strength
        case .hiit: .hiit
        case .yoga: .yoga
        case .rowing: .rowing
        case .elliptical: .elliptical
        case .indoorRunning: .indoorRunning
        case .cycling: .cycling
        case .indoorCycling: .indoorCycling
        case .poolSwimming: .poolSwimming
        case .openWaterSwimming: .openWaterSwimming
        case .triathlon: .triathlon
        case .downhillSkiing: .downhillSkiing
        case .crossCountrySkiing: .crossCountrySkiing
        case .snowboarding: .snowboarding
        }
    }

    /// The session of `sport`: same raw value. Every sport of the table is
    /// recorded today; `nil` is for one that would only be read.
    public init?(sport: SportID) {
        self.init(rawValue: sport.rawValue)
    }

    /// How the pickers name this activity — « Marche », « Course » — the same
    /// words the favourite sports list in Réglages and in onboarding (#835).
    /// One table rather than one per screen: the phone
    /// sheet and the watch screen ask the same question, and a user who picked
    /// « Course » in Réglages must read the same word on the wrist.
    public var label: String {
        sport.descriptor.label
    }

    /// The figure the pickers draw. `ActivityGlyph` rather than `FouleeIcon`
    /// because the watch app, which uses it too, has no
    /// DesignSystem — the exact cross-target mismatch `ActivityMode+Icon`
    /// documents.
    public var icon: String {
        sport.descriptor.glyph
    }

    /// How the app names a session of this activity to the person doing it,
    /// while it runs: « Ta marche » / « Ta course ».
    ///
    /// Spelled here rather than on either surface because two of them show it
    /// at the same moment — `ActiveSessionScreen`'s header on the phone and the
    /// Live Activity's row on the Lock Screen — and #222 asked for one voice
    /// across the surfaces a user sees during a session. A literal in each
    /// would let them drift, which is exactly what happened when #225 moved
    /// only the Lock Screen.
    ///
    /// Distinct from `label` (« Marche » / « Course »), the short form the
    /// lists need; no new word either way. The
    /// neutral « Ta sortie » is not here on purpose: it belongs to the one
    /// caller that can fail to have a `SessionActivity` at all
    /// (`SessionActivityAttributes`, for a mirrored outing).
    public var sessionTitle: String {
        sport.descriptor.sessionTitle ?? ""
    }

    /// Kilocalories per step used by `SessionRecord.estimatedCalories`.
    ///
    /// The phone deliberately writes no `activeEnergyBurned` samples (they
    /// would double-count the daily total — see `HealthWorkoutsClient+Live`), so for
    /// a phone-recorded session this estimate is the *only* energy figure that
    /// will ever exist: it is stored as workout metadata and read back by
    /// `WorkoutSummary.init(workout:)`. A single constant would therefore have
    /// stamped every run with a walking figure, permanently (issue #223).
    ///
    /// Both numbers are order-of-magnitude estimates, not measurements — the
    /// walking one is the pre-existing 0.04 kcal/step, kept exactly as it was
    /// so no walk anyone has already recorded changes value. Running is
    /// derived the same way: ≈1 kcal/kg/km against walking's ≈0.5, over a
    /// stride roughly 1.4× longer, which lands near 0.09 kcal/step for a
    /// ~70 kg runner. A watch-recorded session ignores this entirely — it
    /// measures real energy, and `WorkoutSummary` now prefers that.
    public var kcalPerStep: Double {
        sport.descriptor.kcalPerStep ?? 0
    }
}
