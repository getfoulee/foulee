import Foundation

/// The leg of an outing under way on the watch: everything that belongs to it
/// and to no other leg, held as one value.
///
/// A change of sport replaces the value whole (`changed(to:at:pausedBefore:)`),
/// so nothing of the leg that ended can be carried into the next by a reset
/// left out: its counters, its clock, its heart rate and its pace all start
/// over together.
nonisolated public struct LegInFlight: Equatable, Sendable {
    /// Tells the leg in flight from the finished ones in one list.
    public let id: UUID
    /// The sport the leg is recorded as, which Santé receives.
    public let activity: SessionActivity
    /// The leg's place in its outing, as its workout is stamped
    /// (`OutingLeg`). Kept on the leg: after a relaunch the legs before it
    /// are not all in the list (one Santé never took, a read that failed),
    /// so their count is not the index.
    public var index = 0
    /// When the leg began and what it paused: its builder counts from there.
    public var clock: SessionClock
    /// What the leg has measured so far, as of its builder's last batch.
    public var totals = WatchActivityTotals.zero
    /// The leg's average heart rate; `nil` before the first reading.
    public var averageHeartRate: Double?
    /// The wearer's recent speed, from the leg's own distance: a new builder
    /// counts from zero, so the estimate starts over with it.
    public var pace: PaceEstimator

    public init(_ activity: SessionActivity, startedAt: Date, id: UUID = UUID()) {
        self.init(activity, clock: SessionClock(startedAt: startedAt), id: id)
    }

    private init(_ activity: SessionActivity, clock: SessionClock, id: UUID = UUID()) {
        self.id = id
        self.activity = activity
        self.clock = clock
        pace = PaceEstimator(startingAt: clock.startedAt)
    }

    public var startedAt: Date { clock.startedAt }

    /// The leg as the outing's list holds it, running (`end` is `nil`) or
    /// closed at `end`.
    public func segment(endingAt end: Date?) -> WatchWorkoutSegment {
        WatchWorkoutSegment(
            id: id,
            activity: activity,
            start: clock.startedAt,
            end: end,
            steps: totals.steps,
            distanceMeters: totals.distanceMeters,
            activeCalories: totals.activeCalories,
            pausedDuration: clock.pausedDuration,
            pausedSince: clock.pausedSince,
            averageHeartRate: averageHeartRate
        )
    }

    /// A change of sport at `boundary`: the leg closed there, and the leg of
    /// `activity` that takes over with nothing measured.
    ///
    /// `pausedBefore` is what this leg had paused when the change began. The
    /// closed leg keeps that and no pause under way; a pause that landed
    /// while the change was written goes to the next leg's clock.
    public func changed(
        to activity: SessionActivity,
        at boundary: Date,
        pausedBefore: TimeInterval
    ) -> (closed: WatchWorkoutSegment, next: LegInFlight) {
        var closed = segment(endingAt: boundary)
        closed.pausedDuration = pausedBefore
        closed.pausedSince = nil
        var next = LegInFlight(activity, clock: clock.handedOver(at: boundary, pausedBefore: pausedBefore))
        next.index = index + 1
        return (closed, next)
    }
}
