import Foundation

/// The live pace of the iPhone's outing and its kilometres, both read from
/// the outing's counters as they move (#1143, #1211).
nonisolated public struct OutingPace: Equatable, Sendable {
    private var estimator = PaceEstimator()
    /// `nil` for an outing whose kilometres are not told.
    private var recorder: SplitRecorder?
    /// The pace over the last few hundred metres, in seconds per kilometre,
    /// rounded as the sport shows it; `nil` before there is one.
    public private(set) var recent: TimeInterval?

    public init() {
        recorder = SplitRecorder()
    }

    /// Stops telling the kilometres: an outing picked up after a relaunch
    /// has lost the readings its kilometres were timed from.
    public mutating func forgetKilometres() {
        recorder = nil
    }

    /// Takes the counters of `session` as they stand at `now`. Returns the
    /// kilometre this reading crossed, to announce; `nil` otherwise.
    public mutating func record(_ session: SessionRecord, at now: Date) -> KilometreSplit? {
        estimator.record(MovementSample(date: now, distanceMeters: session.distanceMeters))
        recent = estimator.pace(at: now).map { session.activity.quantised(pace: $0) }
        guard var recorder else { return nil }
        let crossed = recorder.splits.count
        recorder.record(
            distanceMeters: session.distanceMeters,
            elapsed: session.elapsed,
            steps: session.steps,
            activity: session.activity
        )
        self.recorder = recorder
        return recorder.splits.count > crossed ? recorder.splits.last : nil
    }
}
