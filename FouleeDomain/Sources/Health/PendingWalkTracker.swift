import Foundation

/// The bookkeeping around a walk started from the home: the baseline taken as
/// it starts, and the optimistic overlay applied once it ends.
///
/// The overlay makes the home + widgets show a walk instantly. The iPhone takes
/// up to a minute to flush a walk's steps and distance into HealthKit, and
/// waiting for that is what made the dashboard feel stale. `targetSteps` is the
/// total expected once HealthKit catches up (pre-walk baseline + the walk's own
/// measurement); the home displays `max(healthKit, target)`, so the overlay
/// dissolves by itself the moment HealthKit reaches it — it can never
/// double-count. Only steps + distance, which the walk measures directly;
/// minutes/calories stay HealthKit-driven (faking exercise minutes could
/// falsely complete a streak).
nonisolated public struct PendingWalkTracker: Equatable, Sendable {
    /// The totals the overlay holds up until HealthKit reaches them.
    private struct Pending: Equatable, Sendable {
        var targetSteps: Int
        var targetDistanceKm: Double
        /// startOfDay when the walk was registered — the overlay is only
        /// meaningful for that day's totals.
        var day: Date
        var registeredAt: Date
    }

    /// The two numbers the widget may not fall below while a walk is pending.
    public struct Floor: Equatable, Sendable {
        public var steps: Int
        public var distanceKm: Double
    }

    /// The overlay is a short-lived patch while HealthKit reconciles a walk,
    /// not a durable state — past this, trust HealthKit even if it never
    /// reaches the target.
    static let lifetime: TimeInterval = 60 * 60

    private var pending: Pending?
    /// The day as the outing started (#1212): the end adds the outing's own.
    public private(set) var goalDay: FinishedOutingGoal.Day?
    private var baselineSteps = 0
    private var baselineDistanceKm = 0.0

    /// Last raw HealthKit totals (no overlay applied), so `walkWillStart`
    /// baselines on real data — a snapshot-based baseline would compound the
    /// previous walk's overlay into the next walk's target.
    private var lastRawMetrics: HealthMetrics = .zero

    /// The day `lastRawMetrics` was measured on. Kept because that baseline
    /// survives failed reads (issue #203): without a stamp, an evening total
    /// would baseline a walk taken after midnight and the overlay would show
    /// yesterday's steps plus the walk as today's — for as long as the reads
    /// keep failing, and beyond, since a caught-up read can't retire a target
    /// that high.
    private var lastRawMetricsDay: Date?

    public init() {}

    /// The totals the overlay is currently holding up, or nil when no walk is
    /// pending. The overlay lifts the published counters above raw HealthKit
    /// exactly like the Connect IQ one, so the widget process has to be told
    /// about it or it would drop the walk on its very next render (#214).
    public var floor: Floor? {
        pending.map { Floor(steps: $0.targetSteps, distanceKm: $0.targetDistanceKm) }
    }

    /// `metrics` with the freshly-walked steps and distance shown until
    /// HealthKit's own totals reach them.
    public func overlaid(_ metrics: HealthMetrics) -> HealthMetrics {
        var shown = metrics
        shown.steps = max(metrics.steps, pending?.targetSteps ?? 0)
        shown.distanceKm = max(metrics.distanceKm, pending?.targetDistanceKm ?? 0)
        return shown
    }

    /// Snapshot today's totals just before a walk begins, so when it finishes
    /// the walk's contribution lands on top of the right baseline.
    ///
    /// A baseline measured on another day is worth no more than an unmeasured
    /// one: today starts at 0, and the overlay covers the walk alone.
    public mutating func walkWillStart(goalDay: FinishedOutingGoal.Day?, now: Date, calendar: Calendar = .current) {
        self.goalDay = goalDay
        guard lastRawMetricsDay == calendar.startOfDay(for: now) else {
            baselineSteps = 0
            baselineDistanceKm = 0
            return
        }
        baselineSteps = lastRawMetrics.steps
        baselineDistanceKm = lastRawMetrics.distanceKm
    }

    /// A walk just finished: overlay its steps + distance on the baseline.
    public mutating func walkFinished(steps: Int, distanceKm: Double, now: Date, calendar: Calendar = .current) {
        pending = Pending(
            targetSteps: baselineSteps + steps,
            targetDistanceKm: baselineDistanceKm + distanceKm,
            day: calendar.startOfDay(for: now),
            registeredAt: now
        )
    }

    /// A metrics read came back: `metrics` is nil when it was refused.
    ///
    /// Only a leg that answered may move the walk baseline (issue #203):
    /// baselining the next walk on an unmeasured 0 would make the post-walk
    /// overlay target far too low, so it would dissolve at once instead of
    /// covering the HealthKit lag it exists for. Stamped with the day it was
    /// measured on, so it can't outlive it.
    ///
    /// Then drops the overlay once HealthKit's own step count reaches the
    /// expected total — from there real data is complete, and keeping the
    /// overlay could mask a later edit/deletion in the Health app. The target
    /// gets a small tolerance because CMPedometer (which measured the walk)
    /// usually counts a bit more than the coprocessor total HealthKit reports —
    /// and the app deliberately never writes steps itself. Also drops it when
    /// the day changes or after `lifetime`: a stale overlay would show
    /// yesterday's post-walk totals as today's, in the app and widgets.
    ///
    /// Only a measured total can prove HealthKit caught up — a `.zero`
    /// fallback would clear a short walk's overlay outright, its target sitting
    /// inside the tolerance. The two clock-based reasons need no measurement
    /// and keep running: an overlay from yesterday must expire even if today's
    /// read fails, or it would ride the new day for as long as the reads keep
    /// failing.
    public mutating func measured(_ metrics: HealthMetrics?, now: Date, calendar: Calendar = .current) {
        if let metrics {
            lastRawMetrics = metrics
            lastRawMetricsDay = calendar.startOfDay(for: now)
        }
        guard let pending else { return }
        let tolerance = max(50, pending.targetSteps / 50)
        let caughtUp = metrics.map { $0.steps >= pending.targetSteps - tolerance } ?? false
        let dayChanged = calendar.startOfDay(for: now) != pending.day
        let expired = now.timeIntervalSince(pending.registeredAt) >= Self.lifetime
        if caughtUp || dayChanged || expired {
            self.pending = nil
        }
    }
}
