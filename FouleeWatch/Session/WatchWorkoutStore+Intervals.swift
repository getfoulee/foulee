import FouleeDomain
import FouleeHealth
import Foundation

/// An interval plan under way (#880), and when its step began on the clock:
/// the plan counts active time, Santé's segments want dates.
nonisolated struct IntervalRun: Codable, Equatable, Sendable {
    var progress: IntervalProgress
    var stepStartedAt: Date
    /// The steps done, for the iPhone (#881).
    var done: [IntervalStepRecord] = []

    /// Closes the step under way at `end`, having covered up to `distance`.
    mutating func record(endingAt end: Date, distance: Double, measuresDistance: Bool) {
        guard let step = progress.currentStep else { return }
        done.append(IntervalStepRecord(
            kind: step.kind,
            repetition: step.repetition,
            start: stepStartedAt,
            end: max(end, stepStartedAt),
            distanceMeters: measuresDistance ? max(0, distance - progress.stepStartDistance) : nil
        ))
    }
}

/// What the screen shows of an interval plan (#880).
nonisolated struct IntervalStatus: Equatable, Sendable {
    /// The step under way; `nil` once the plan is done.
    var step: IntervalStep?
    var stepIndex: Int
    var repeats: Int
    var remaining: IntervalProgress.Remaining?
    /// When a timed step ends, for a countdown the screen runs on its own;
    /// `nil` for any other step, and while paused.
    var endsAt: Date?
    var effortsDone: Int
}

/// Custom intervals on the wrist (#880), as Garmin's « Intervalles » button
/// builds them: the plan is chosen before the session starts, the steps hand
/// over on their own at their goal, « Suivant » ends an open one.
///
/// Each step is written into the workout as a segment. The engine is
/// `IntervalProgress`, pure and tested in FouleeDomain; it counts the
/// session's active time, so a pause pauses the step too.
extension WatchWorkoutStore {
    static let intervalRunKey = "session.intervalRun"

    /// Starts `plan` from where the session stands.
    func startIntervals(_ plan: IntervalPlan) {
        guard case .active = state else { return }
        let now = clock()
        let outing = WatchActivityTotals.of(allLegs(at: now), at: now)
        intervals = IntervalRun(
            progress: IntervalProgress(plan: plan, elapsed: outing.elapsed, distance: outing.distanceMeters),
            stepStartedAt: now
        )
        saveIntervals()
        refreshActivityTotals(at: now)
    }

    /// « Suivant »: ends the step under way now, whatever its goal. A paused
    /// session resumes first: a step never starts stopped.
    func nextIntervalStep() async {
        guard case .active = state, !isSaving, var run = intervals, !run.progress.isFinished else { return }
        if isPaused { resume() }
        let now = clock()
        let outing = WatchActivityTotals.of(allLegs(at: now), at: now)
        let interval = DateInterval(start: run.stepStartedAt, end: max(now, run.stepStartedAt))
        run.record(endingAt: now, distance: outing.distanceMeters, measuresDistance: measuresDistance)
        run.progress.skip(elapsed: outing.elapsed, distance: outing.distanceMeters)
        run.stepStartedAt = now
        intervals = run
        saveIntervals()
        refreshActivityTotals(at: now)
        await markSegment(interval)
    }

    /// The plan at these totals, a step whose goal is met handed to the next.
    func intervalStatus(at now: Date, elapsed: TimeInterval, distance: Double) -> IntervalStatus? {
        guard var run = intervals else { return nil }
        let before = run
        if !run.progress.advance(elapsed: elapsed, distance: distance).isEmpty {
            // The new step began where the goal was met, before `now` by the
            // active time since: pauses inside that gap are ignored.
            let began = now.addingTimeInterval(-max(0, elapsed - run.progress.stepStartElapsed))
            let finished = DateInterval(start: run.stepStartedAt, end: max(began, run.stepStartedAt))
            // The step that ended, up to where the next one began.
            var ended = before
            ended.record(endingAt: began, distance: run.progress.stepStartDistance, measuresDistance: measuresDistance)
            run.done = ended.done
            run.stepStartedAt = began
            intervals = run
            saveIntervals()
            Task { await markSegment(finished) }
        }
        let progress = run.progress
        let remaining = progress.remaining(elapsed: elapsed, distance: distance)
        let endsAt: Date? = if case .time(let left)? = remaining, pausedSince == nil { now.addingTimeInterval(left) } else { nil }
        return IntervalStatus(
            step: progress.currentStep,
            stepIndex: progress.stepIndex,
            repeats: progress.plan.repeats,
            remaining: remaining,
            endsAt: endsAt,
            effortsDone: progress.plan.effortsDone(before: progress.stepIndex)
        )
    }

    private var measuresDistance: Bool {
        currentActivity.sport.descriptor.measuresDistance
    }

    /// The sets of a strength session and the steps of an interval plan,
    /// sent to the iPhone as the session ends (#881); nothing without either.
    /// The wrist keeps each exercise's last set for the next start (#949).
    /// Returns what it sent, for the workout to keep too (#995).
    func sendSessionDetail(endingAt end: Date) -> SessionDetail? {
        rememberLastSets()
        var steps = intervals
        let outing = WatchActivityTotals.of(allLegs(at: end), at: end)
        steps?.record(endingAt: end, distance: outing.distanceMeters, measuresDistance: measuresDistance)
        let library = exerciseLibrary
        let names = Dictionary(uniqueKeysWithValues: library.custom.map { ($0.id, $0.name) })
        let detail = SessionDetail(
            leg: OutingLeg(outingID: outingID, index: finishedLegs.count),
            start: legStartedAt,
            strength: strength?.session,
            intervals: steps?.done,
            exerciseNames: names.filter { id, _ in strength?.sets.contains { $0.exercise == id } == true }
        )
        guard !detail.isEmpty else { return nil }
        sendDetail(detail)
        return detail
    }

    /// Called by the screen when a countdown reaches zero, between two
    /// batches from HealthKit: a rest or an interval step that is over shows
    /// what comes next (#1036).
    func refreshNow() {
        refreshActivityTotals(at: clock())
    }

    /// The plan of a session the watch relaunches, kept until then.
    func savedIntervalRun() -> IntervalRun? {
        (strengthPreferences.object(forKey: Self.intervalRunKey) as? Data)
            .flatMap { try? JSONDecoder().decode(IntervalRun.self, from: $0) }
    }

    /// Keeps the plan under way for a relaunch; clears it without one.
    func saveIntervals() {
        strengthPreferences.set(intervals.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.intervalRunKey)
    }

    /// Writes a set or a step into the workout. A segment that will not save
    /// is only logged: the session goes on.
    func markSegment(_ interval: DateInterval) async {
        guard let handle = sessionHandle else { return }
        do {
            try await handle.addSegment(interval)
        } catch {
            FouleeLog.session.error("segment non marqué : \(error.localizedDescription, privacy: .public)")
        }
    }
}
