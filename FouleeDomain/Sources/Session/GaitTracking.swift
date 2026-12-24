import Foundation

/// The walk and the run of one outing, as the watch follows them (ADR 0002):
/// the sport named on screen, the change detected and not yet recorded, and
/// whether the wearer kept the sport.
///
/// The screen follows the detection at once; the recording waits until the
/// new sport has held (`minimumLegDuration(becoming:)`). Between the two the
/// screen and the leg disagree, and every transition here says which one wins.
/// The sport the leg in flight records is passed in: this value never decides
/// it.
nonisolated public struct GaitTracking: Equatable, Sendable {
    /// The sport named on screen.
    public private(set) var shown: SessionActivity
    /// A confirmed change waiting to become a leg, dated from the boundary,
    /// timed from the decision.
    public private(set) var pending: ActivitySwitchDetector.Switch?
    /// « Garder »: no change of sport until « Détection auto » or the end.
    public private(set) var keepsSport = false

    public init(showing activity: SessionActivity = .walking) {
        shown = activity
    }

    /// The shortest stretch that deserves a workout of its own.
    ///
    /// Chosen with the user, and low on purpose: they would rather tidy an
    /// occasional stray workout than lose the accuracy of a boundary. Below
    /// this a leg is shorter than the gap between two readings.
    public static let minimumLegDuration: TimeInterval = 15

    /// The shortest run worth recording, three times the walk's (issue #390).
    ///
    /// The two mistakes do not cost the same. A missed walk is a run that goes
    /// on a little longer; a phantom run is a workout in Santé that never
    /// happened. A real run lasts; crossing a street at a trot does not.
    /// Waiting costs no accuracy: the cut is still dated from where the run
    /// began (ADR 0002, D7).
    public static let minimumRunDuration: TimeInterval = 45

    /// How long a change to `activity` has to hold before it is recorded.
    public static func minimumLegDuration(becoming activity: SessionActivity) -> TimeInterval {
        activity == .running ? minimumRunDuration : minimumLegDuration
    }

    /// Name `activity` on screen: the detection starts, or starts over, from it.
    public mutating func show(_ activity: SessionActivity) {
        shown = activity
    }

    /// The detection confirmed a change while the leg in flight records
    /// `recording`. `false` when it is not followed: a sport that never
    /// switches by itself, or one the wearer kept.
    ///
    /// The screen names the new sport at once. A change back to the sport
    /// recorded cancels the one waiting, except while a leg is being changed
    /// (`isChangingLeg`): the sport recorded is then about to change, so the
    /// change is kept whatever it leads to and judged once the leg is written
    /// (`settle(recording:)`).
    public mutating func detected(
        _ confirmed: ActivitySwitchDetector.Switch,
        recording: SessionActivity,
        isChangingLeg: Bool
    ) -> Bool {
        guard recording.sport.descriptor.followsGaitChanges, !keepsSport else { return false }
        shown = confirmed.activity
        pending = confirmed.activity == recording && !isChangingLeg ? nil : confirmed
        return true
    }

    /// A pause: standing still is not a change of sport, so the change
    /// waiting is dropped. It was on screen already: the screen goes back to
    /// `recording`, the sport Santé receives (#1553).
    public mutating func pause(recording: SessionActivity) {
        pending = nil
        shown = recording
    }

    /// The change waiting, once it has held long enough at `now`; it is then
    /// no longer waiting. Counted from the decision, never from the
    /// back-dated boundary: a switch noticed late would otherwise be cut on
    /// arrival, before any reading could contradict it (issue #331).
    public mutating func takeDue(at now: Date) -> ActivitySwitchDetector.Switch? {
        guard let pending,
              now.timeIntervalSince(pending.confirmedAt) >= Self.minimumLegDuration(becoming: pending.activity)
        else { return nil }
        self.pending = nil
        return pending
    }

    /// A leg was just changed and now records `recording`: a change detected
    /// meanwhile back to that sport is moot.
    public mutating func settle(recording: SessionActivity) {
        if pending?.activity == recording { pending = nil }
    }

    /// The outing is over, or starts over: nothing waits.
    public mutating func dropPending() {
        pending = nil
    }

    /// « Garder »: keep `recording` until the end. The change waiting is
    /// dropped and the screen names the sport kept. `false`, and nothing
    /// changes, for a sport that never switches or one already kept.
    public mutating func keep(recording: SessionActivity) -> Bool {
        guard detection(recording: recording) == .automatic(recording: recording) else { return false }
        keepsSport = true
        pending = nil
        shown = recording
        return true
    }

    /// « Détection auto »: follow the pace again. `false` when the sport was
    /// not kept.
    public mutating func detectAgain() -> Bool {
        guard keepsSport else { return false }
        keepsSport = false
        return true
    }

    /// What Contrôles offers while the leg records `recording`; `nil` for a
    /// sport that never switches by itself.
    public func detection(recording: SessionActivity) -> GaitDetection? {
        guard recording.sport.descriptor.followsGaitChanges else { return nil }
        return keepsSport ? .kept(recording) : .automatic(recording: recording)
    }
}
