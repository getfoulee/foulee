import Foundation

/// Immutable-ish snapshot of an in-flight or finished walk. The store mutates
/// a `var` of this; the view reads it directly.
///
/// `Codable` for the iPhone's outing journal (#1572), which writes it under
/// these property names, and reads it back with `init(from:)` below.
nonisolated public struct SessionRecord: Codable, Equatable, Sendable {
    public var startedAt: Date
    public var endedAt: Date?
    public var elapsed: TimeInterval = 0
    public var steps: Int = 0
    public var distanceMeters: Double = 0
    /// Cumulative elevation gain (metres) measured by the barometer.
    public var elevationGainMeters: Double = 0
    /// Cumulative descent (metres), measured the same way (issue #564).
    public var elevationLossMeters: Double = 0

    /// What this session is, and what Santé will record it as (issue #223).
    /// Defaults to `.walking`: it is what every session the app ever wrote was
    /// stamped with, so a caller that doesn't set it keeps the old behaviour
    /// rather than getting a surprise. `ActiveSessionStore.start` sets it from the
    /// sport the user started (#743).
    public var activity: SessionActivity = .walking

    /// Steps measured over each activity's own stretches (issue #247).
    ///
    /// `nil` when the outing was never segmented — an install where motion
    /// recognition is unavailable or refused, or a session that predates it.
    /// The estimate below then falls back to exactly what it always was.
    public var stepsByActivity: [SessionActivity: Int]?

    /// The weight read in Santé when the session started (#1030); `nil` when
    /// refused or never recorded, and the estimate keeps its 70 kg.
    public var bodyMassKg: Double?

    /// The weight every rate below was set for.
    public static let referenceBodyMassKg = 70.0

    /// The estimate's scale: energy spent moving grows with the mass moved.
    /// A weight outside 30–250 kg is taken for a typing slip and ignored.
    var bodyMassFactor: Double {
        guard let bodyMassKg, (30...250).contains(bodyMassKg) else { return 1 }
        return bodyMassKg / Self.referenceBodyMassKg
    }

    /// Quick estimate while a Watch HR feed isn't connected — kilocalories per
    /// step, at the rate of the activity those steps were taken at (see
    /// `SessionActivity.kcalPerStep`).
    ///
    /// Not "replaced by HKWorkout's own computation once the session is saved",
    /// as this comment used to claim: the phone writes no energy samples at
    /// all, so this value goes into the workout's metadata and is what the
    /// résumé and detail sheets show forever. Only a session recorded with real
    /// energy samples — the watch, Forme, Garmin — carries a measurement to
    /// prefer over it (`WorkoutSummary.init(workout:)`).
    ///
    /// **Priced per stretch since issue #247**, and that is strictly better
    /// than the single rate it replaces — with or without automatic detection.
    /// A rate of 0.04 against 0.09 means a genuinely mixed outing was out by up
    /// to 2.25× whichever way it was labelled, and the picker of #224 could not
    /// help: ten minutes of walking then twenty of running is neither.
    ///
    /// A homogeneous outing lands on exactly the figure it always did — one
    /// stretch, one rate, the same multiplication — scaled by the weight read
    /// in Santé since #1030.
    public var estimatedCalories: Int {
        // A sport without steps is priced by the minute (#745).
        Int(referenceCalories * bodyMassFactor)
    }

    /// The estimate for a 70 kg body.
    private var referenceCalories: Double {
        if let perMinute = activity.sport.descriptor.kcalPerMinute {
            return elapsed / 60 * perMinute
        }
        guard let stepsByActivity, !stepsByActivity.isEmpty else {
            return Double(steps) * activity.kcalPerStep
        }
        return stepsByActivity.reduce(0) { total, entry in
            total + Double(entry.value) * entry.key.kcalPerStep
        }
    }

    public var distanceKm: Double {
        distanceMeters / 1_000
    }

    public init(
        startedAt: Date,
        endedAt: Date? = nil,
        elapsed: TimeInterval = 0,
        steps: Int = 0,
        distanceMeters: Double = 0,
        elevationGainMeters: Double = 0,
        activity: SessionActivity = .walking,
        stepsByActivity: [SessionActivity: Int]? = nil,
        bodyMassKg: Double? = nil
    ) {
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.elapsed = elapsed
        self.steps = steps
        self.distanceMeters = distanceMeters
        self.elevationGainMeters = elevationGainMeters
        self.activity = activity
        self.stepsByActivity = stepsByActivity
        self.bodyMassKg = bodyMassKg
    }
}

nonisolated public extension SessionRecord {
    /// Only the start is needed: an outing kept on disk by an earlier version
    /// of the app lacks the fields added since, and they take their default
    /// (#1721). A field added above is read here the same way.
    init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        self.init(startedAt: try fields.decode(Date.self, forKey: .startedAt))
        endedAt = try fields.decodeIfPresent(Date.self, forKey: .endedAt)
        elapsed = try fields.decodeIfPresent(TimeInterval.self, forKey: .elapsed) ?? elapsed
        steps = try fields.decodeIfPresent(Int.self, forKey: .steps) ?? steps
        distanceMeters = try fields.decodeIfPresent(Double.self, forKey: .distanceMeters) ?? distanceMeters
        elevationGainMeters = try fields.decodeIfPresent(Double.self, forKey: .elevationGainMeters) ?? elevationGainMeters
        elevationLossMeters = try fields.decodeIfPresent(Double.self, forKey: .elevationLossMeters) ?? elevationLossMeters
        activity = try fields.decodeIfPresent(SessionActivity.self, forKey: .activity) ?? activity
        stepsByActivity = try fields.decodeIfPresent([SessionActivity: Int].self, forKey: .stepsByActivity)
        bodyMassKg = try fields.decodeIfPresent(Double.self, forKey: .bodyMassKg)
    }
}
