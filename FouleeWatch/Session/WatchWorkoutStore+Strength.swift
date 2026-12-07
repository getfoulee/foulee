import FouleeDomain
import FouleeHealth
import Foundation

/// What the screen shows of a strength session (#876): the sets done, the
/// rest in progress, and the rest the next set will get.
nonisolated struct StrengthStatus: Equatable, Sendable {
    var sets: Int
    /// When the rest in progress ends; `nil` during a set.
    var restUntil: Date?
    var rest: RestDuration
}

/// A strength session on the wrist (#876): « Série terminée » closes the set
/// under way and starts the rest, counted down; the next set starts when the
/// rest ends, or on « Passer ».
///
/// Each set is written into the workout as a segment, so Santé keeps the
/// sets inside the session and a relaunch finds them again. The rhythm itself
/// is `StrengthSetTracker`, pure and tested in FouleeDomain.
extension WatchWorkoutStore {
    /// The rest the next set will get: the one last chosen.
    var restDuration: RestDuration {
        RestDurationPreference.read(from: restPreferences)
    }

    /// « Série terminée ». Ignored outside a strength session, while saving,
    /// while paused or during a rest.
    func finishSet() async {
        guard case .active = state, !isSaving, !isPaused, var tracker = strength else { return }
        let now = clock()
        let count = tracker.sets.count
        tracker.finishSet(at: now, rest: restDuration)
        guard tracker.sets.count > count, let set = tracker.sets.last else { return }
        strength = tracker
        refreshActivityTotals(at: now)
        guard let handle = sessionHandle else { return }
        do {
            try await handle.addSegment(DateInterval(start: set.start, end: set.end))
        } catch {
            // The set stays on screen; only Santé misses its mark.
            FouleeLog.session.error("série non marquée : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// « Passer »: the next set starts now.
    func skipRest() {
        guard case .active = state else { return }
        strength?.skipRest(at: clock())
        refreshActivityTotals(at: clock())
    }

    /// The rest the next sets get, kept for the next session.
    func chooseRest(_ rest: RestDuration) {
        RestDurationPreference.write(rest, to: restPreferences)
        refreshActivityTotals(at: clock())
    }

    /// Ends a rest that is over: called by the screen when its countdown
    /// reaches zero, between two batches from HealthKit.
    func endRestIfDue() {
        refreshActivityTotals(at: clock())
    }

    /// The tracker at `now`, a rest that is over handed to the next set.
    func strengthStatus(at now: Date) -> StrengthStatus? {
        guard strength != nil else { return nil }
        strength?.advance(to: now)
        guard let tracker = strength else { return nil }
        let restUntil: Date? = if case .rest(_, let until) = tracker.phase { until } else { nil }
        return StrengthStatus(sets: tracker.sets.count, restUntil: restUntil, rest: restDuration)
    }

    /// A strength session picked up after a relaunch: its sets from the
    /// segments HealthKit kept.
    func restoreStrength(startedAt: Date, sets: [DateInterval]) {
        guard strength != nil else { return }
        strength = StrengthSetTracker(start: startedAt, restoring: sets)
    }
}
