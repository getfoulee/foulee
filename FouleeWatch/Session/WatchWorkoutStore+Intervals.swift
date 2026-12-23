import FouleeDomain
import FouleeHealth
import Foundation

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
        let now = date.now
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
        guard case .active = state, !isEnding, var run = intervals, !run.progress.isFinished else { return }
        if isPaused { resume() }
        let now = date.now
        let outing = WatchActivityTotals.of(allLegs(at: now), at: now)
        let interval = run.skip(
            at: now, elapsed: outing.elapsed, distance: outing.distanceMeters, measuresDistance: measuresDistance
        )
        intervals = run
        saveIntervals()
        refreshActivityTotals(at: now)
        await markSegment(interval)
    }

    /// The plan at these totals, a step whose goal is met handed to the next.
    func intervalStatus(at now: Date, elapsed: TimeInterval, distance: Double) -> IntervalStatus? {
        guard var run = intervals else { return nil }
        if let finished = run.advance(at: now, elapsed: elapsed, distance: distance, measuresDistance: measuresDistance) {
            intervals = run
            saveIntervals()
            Task { await markSegment(finished) }
        }
        return run.status(at: now, elapsed: elapsed, distance: distance, isPaused: pausedSince != nil)
    }

    private var measuresDistance: Bool {
        currentActivity.sport.descriptor.measuresDistance
    }

    /// The sets of a strength session and the steps of an interval plan,
    /// sent to the iPhone as the session ends (#881); nothing without either.
    /// The wrist keeps each exercise's last set for the next start (#949).
    /// Returns what it sent, for the workout to keep too (#995).
    func sendSessionDetail(endingAt end: Date) -> SessionDetail? {
        strength.rememberLastSets()
        var steps = intervals
        let outing = WatchActivityTotals.of(allLegs(at: end), at: end)
        steps?.record(endingAt: end, distance: outing.distanceMeters, measuresDistance: measuresDistance)
        let library = strength.exerciseLibrary
        let names = Dictionary(uniqueKeysWithValues: library.custom.map { ($0.id, $0.name) })
        let detail = SessionDetail(
            leg: OutingLeg(outingID: outingID, index: finishedLegs.count),
            start: legStartedAt,
            strength: strength.tracker?.session,
            intervals: steps?.done,
            exerciseNames: names.filter { id, _ in strength.tracker?.sets.contains { $0.exercise == id } == true }
        )
        guard !detail.isEmpty else { return nil }
        sendDetail(detail)
        return detail
    }

    /// Called by the screen when a countdown reaches zero, between two
    /// batches from HealthKit: a rest or an interval step that is over shows
    /// what comes next (#1036).
    func refreshNow() {
        refreshActivityTotals(at: date.now)
    }

    /// The plan of a session the watch relaunches, kept until then.
    func savedIntervalRun() -> IntervalRun? {
        strength.preferences.decoded(IntervalRun.self, forKey: Self.intervalRunKey)
    }

    /// Keeps the plan under way for a relaunch; clears it without one.
    func saveIntervals() {
        strength.preferences.setEncoded(intervals, forKey: Self.intervalRunKey)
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
