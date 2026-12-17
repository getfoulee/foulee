import Foundation

/// One recorded stretch of an outing — its own `HKWorkout` (issues #250, #265).
///
/// It was read from `HKWorkoutActivity` once, when the plan was to segment a
/// single session. HealthKit refuses that (#256), so a stretch is now a
/// **session of its own**, closed and reopened at the boundary — the way Forme
/// does it, and the way Santé ends up with a walk *and* a run rather than one
/// mislabelled outing.
///
/// The values are still measured, not derived: each leg's figures are what its
/// own builder had collected when it closed. The aggregation below stayed
/// exactly as it was, which is the point of having made it a pure function over
/// values in the first place.
nonisolated public struct WatchWorkoutSegment: Equatable, Sendable, Identifiable {
    /// Identifies the leg. Carried because `merged(_:)` folds lists that may
    /// describe the same one.
    public var id: UUID
    public var activity: SessionActivity
    public var start: Date
    /// Nil for the segment in flight.
    public var end: Date?
    public var steps: Int
    public var distanceMeters: Double
    public var activeCalories: Int
    /// Steps per second from the pedometer, for the leg in flight only
    /// (issue #331). `nil` on a closed leg, whose average is the honest figure.
    public var liveCadence: Double?
    /// Time spent paused and since resumed (issue #384).
    public var pausedDuration: TimeInterval = 0
    /// When the pause in progress began; `nil` while the leg is running.
    public var pausedSince: Date?
    /// The leg's average heart rate, from its builder (#1022): `nil`
    /// before the first reading, or without a sensor.
    public var averageHeartRate: Double?

    public init(
        id: UUID,
        activity: SessionActivity,
        start: Date,
        end: Date?,
        steps: Int,
        distanceMeters: Double,
        activeCalories: Int,
        liveCadence: Double? = nil,
        pausedDuration: TimeInterval = 0,
        pausedSince: Date? = nil,
        averageHeartRate: Double? = nil
    ) {
        self.id = id
        self.activity = activity
        self.start = start
        self.end = end
        self.steps = steps
        self.distanceMeters = distanceMeters
        self.activeCalories = activeCalories
        self.liveCadence = liveCadence
        self.pausedDuration = pausedDuration
        self.pausedSince = pausedSince
        self.averageHeartRate = averageHeartRate
    }

    /// How long this segment has been recording.
    ///
    /// Derived from the two HealthKit dates rather than read from
    /// `HKWorkoutActivity.duration`, which is nothing to read at all while a
    /// segment is still running — and a clock that came from one formula during
    /// a segment and another the instant it ended would jump on screen.
    ///
    /// **Paused stretches are left out** (issue #384), as `duration` leaves
    /// them out: the time already paused, and the pause still in progress up
    /// to the instant read. A clock read during a pause therefore stands still.
    public func elapsed(at now: Date) -> TimeInterval {
        let until = end ?? now
        let pausing = pausedSince.map { max(0, until.timeIntervalSince($0)) } ?? 0
        return max(0, until.timeIntervalSince(start) - pausedDuration - pausing)
    }

    /// Fold several readings of the same session into one list.
    ///
    /// Later lists win per `id`. That is the whole point: the segments are read
    /// from `HKLiveWorkoutBuilder.workoutActivities`, from
    /// `currentWorkoutActivity`, and from what the builder's delegate handed
    /// over as each segment ended — three views of one truth, each of which can
    /// be incomplete on its own. Nothing here bets on which: a fresher copy of
    /// a segment simply replaces an older one, and a segment only one source
    /// knows about survives.
    public static func merged(_ lists: [[WatchWorkoutSegment]]) -> [WatchWorkoutSegment] {
        var byID: [UUID: WatchWorkoutSegment] = [:]
        for list in lists {
            for segment in list { byID[segment.id] = segment }
        }
        return byID.values.sorted { $0.start < $1.start }
    }
}

/// Everything measured while doing one activity, across a whole session
/// (issue #250).
///
/// Cumulative, not "since the last switch". On an outing that alternates —
/// which is the one this feature exists for — a per-segment figure would read
/// « Course : 2 min » permanently, resetting every time it got interesting.
/// « Course : 12 min depuis le départ » is the number someone actually wants
/// mid-outing.
nonisolated public struct WatchActivityTotals: Equatable, Sendable {
    public var elapsed: TimeInterval = 0
    public var steps: Int = 0
    public var distanceMeters: Double = 0
    public var activeCalories: Int = 0

    public init(elapsed: TimeInterval = 0, steps: Int = 0, distanceMeters: Double = 0, activeCalories: Int = 0) {
        self.elapsed = elapsed
        self.steps = steps
        self.distanceMeters = distanceMeters
        self.activeCalories = activeCalories
    }

    public var distanceKm: Double { distanceMeters / 1_000 }

    public static let zero = WatchActivityTotals()

    /// « 1480 pas  1,8 km  136 kcal ».
    ///
    /// One string rather than three views: laid out as equal-width columns the
    /// three counters split their own labels mid-word on a 40 mm wrist — « pa /
    /// s », « kc / al » — at the default text size, before Dynamic Type entered
    /// into it. A paragraph wraps between words instead.
    ///
    /// Separated by spaces and not by « · », because on that same wrist the
    /// line wraps as a matter of course and a middle dot left dangling at the
    /// end of a line reads as a missing value. Each number carries its unit, so
    /// the grouping survives without a mark.
    ///
    /// One decimal for the distance, not two: this line refreshes with the
    /// session and a second decimal would flicker without saying anything.
    public var countersText: String {
        kitText("\(steps.groupedText()) pas  \(distanceKm.kmText(fractionDigits: 1))  \(activeCalories.groupedText()) kcal")
    }

    /// Sum every leg, whatever its sport — the outing's own figures.
    ///
    /// The leg in flight has its own builder counting from its own start, so a
    /// screen reading the builder alone would reset to zero the instant the
    /// sport changed (issue #265).
    public static func of(_ segments: [WatchWorkoutSegment], at now: Date) -> WatchActivityTotals {
        segments.reduce(into: .zero) { totals, segment in
            totals.elapsed += segment.elapsed(at: now)
            totals.steps += segment.steps
            totals.distanceMeters += segment.distanceMeters
            totals.activeCalories += segment.activeCalories
        }
    }

    /// Sum every segment of `activity`. Segments of the other one are skipped,
    /// so the two totals never overlap and never double-count.
    public static func of(
        _ activity: SessionActivity,
        in segments: [WatchWorkoutSegment],
        at now: Date
    ) -> WatchActivityTotals {
        segments.lazy.filter { $0.activity == activity }.reduce(into: .zero) { totals, segment in
            totals.elapsed += segment.elapsed(at: now)
            totals.steps += segment.steps
            totals.distanceMeters += segment.distanceMeters
            totals.activeCalories += segment.activeCalories
        }
    }
}

/// A stretch of an outing — a leg, a sport's share — as VoiceOver says it
/// (issue #600): duration, distance, pace and cadence in words, the pace left
/// out where `paceText(overKm:)` would be.
nonisolated func spokenStretchText(duration: TimeInterval, distanceKm: Double, cadence: String?) -> String {
    [
        spokenDurationText(seconds: duration),
        MetricID.distance.spokenText(distanceKm),
        duration.spokenPaceText(overKm: distanceKm),
        cadence
    ]
    .compactMap { $0 }
    .joined(separator: ", ")
}
