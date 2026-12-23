import Foundation

/// An interval plan under way on the wrist (#880), and when its step began on
/// the clock: the plan counts active time, Santé's segments want dates.
///
/// Kept for a relaunch under `session.intervalRun`: its coded form must not
/// change.
nonisolated public struct IntervalRun: Codable, Equatable, Sendable {
    public var progress: IntervalProgress
    public var stepStartedAt: Date
    /// The steps done, for the iPhone (#881).
    public var done: [IntervalStepRecord] = []

    public init(progress: IntervalProgress, stepStartedAt: Date, done: [IntervalStepRecord] = []) {
        self.progress = progress
        self.stepStartedAt = stepStartedAt
        self.done = done
    }

    /// Closes the step under way at `end`, having covered up to `distance`.
    public mutating func record(endingAt end: Date, distance: Double, measuresDistance: Bool) {
        guard let step = progress.currentStep else { return }
        done.append(IntervalStepRecord(
            kind: step.kind,
            repetition: step.repetition,
            start: stepStartedAt,
            end: max(end, stepStartedAt),
            distanceMeters: measuresDistance ? max(0, distance - progress.stepStartDistance) : nil
        ))
    }

    /// Hands a step whose goal is met at these totals to the next. Returns the
    /// stretch of the step that ended, for the workout's segment; `nil` when
    /// no new step began.
    ///
    /// The new step began where the goal was met, before `now` by the active
    /// time since: pauses inside that gap are ignored.
    public mutating func advance(
        at now: Date,
        elapsed: TimeInterval,
        distance: Double,
        measuresDistance: Bool
    ) -> DateInterval? {
        let before = self
        guard !progress.advance(elapsed: elapsed, distance: distance).isEmpty else { return nil }
        let began = now.addingTimeInterval(-max(0, elapsed - progress.stepStartElapsed))
        let finished = DateInterval(start: stepStartedAt, end: max(began, stepStartedAt))
        // The step that ended, up to where the next one began.
        var ended = before
        ended.record(endingAt: began, distance: progress.stepStartDistance, measuresDistance: measuresDistance)
        done = ended.done
        stepStartedAt = began
        return finished
    }

    /// « Suivant »: ends the step under way at `now`, whatever its goal.
    /// Returns the stretch of the step that ended, for the workout's segment.
    public mutating func skip(
        at now: Date,
        elapsed: TimeInterval,
        distance: Double,
        measuresDistance: Bool
    ) -> DateInterval {
        let interval = DateInterval(start: stepStartedAt, end: max(now, stepStartedAt))
        record(endingAt: now, distance: distance, measuresDistance: measuresDistance)
        progress.skip(elapsed: elapsed, distance: distance)
        stepStartedAt = now
        return interval
    }

    /// What the screen shows of the plan at these totals. A timed step gives
    /// the instant it ends, except while paused.
    public func status(at now: Date, elapsed: TimeInterval, distance: Double, isPaused: Bool) -> IntervalStatus {
        let remaining = progress.remaining(elapsed: elapsed, distance: distance)
        let endsAt: Date? = if case .time(let left)? = remaining, !isPaused { now.addingTimeInterval(left) } else { nil }
        return IntervalStatus(
            step: progress.currentStep,
            stepIndex: progress.stepIndex,
            repeats: progress.plan.repeats,
            remaining: remaining,
            endsAt: endsAt,
            effortsDone: progress.plan.effortsDone(before: progress.stepIndex)
        )
    }
}
