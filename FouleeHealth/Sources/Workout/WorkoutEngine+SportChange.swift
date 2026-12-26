@preconcurrency import CoreLocation
import FouleeDomain
import Foundation

// MARK: - Changing sport

nonisolated public extension WorkoutEngine {
    /// How a change of sport went. The session of the leg before is over
    /// either way: `finish` ends it before anything is saved.
    struct SportChange: Sendable {
        /// Why the leg before is not saved yet, `nil` once it is. Its builder
        /// is still alive, so the end of the outing can save it.
        public var unsaved: (any Error)?
        /// The session recording the new sport from the boundary on, or why
        /// none opened: nothing more is recorded until the outing ends.
        public var next: Result<WorkoutSessionHandle, any Error>
    }

    /// Change the sport of an outing at `boundary` (#730).
    ///
    /// HealthKit records one sport per session and refuses a sub-activity of
    /// another one (« Cannot add subactivity of type
    /// HKWorkoutActivityTypeRunning », #256). So a change of sport saves the
    /// leg in flight up to the boundary and opens a session of the new sport
    /// from it, the way Forme does (ADR 0002, D7): Santé gets a walk and a
    /// run, each typed right, with no gap between them.
    ///
    /// **A failure never costs what came before, nor what comes after**: the
    /// leg in flight is saved before the next one is tried, and the next one
    /// is tried even when that save failed, since the session it would have
    /// gone on measuring with is already over.
    ///
    /// Both steps are given up on once `deadline` passes (ADR 0029, D3): a
    /// change that never ended held « Arrêter » behind it.
    /// - Parameter leg: the session of the leg in flight, and the outing's
    ///   route, of which the leg keeps its slice.
    /// - Parameter next: the sport from `boundary` on, and the leg it is
    ///   stamped as (#316).
    /// - Parameter deadline: `wait` returns when a step is given up on;
    ///   `late` is offered the next session when it opens after that, takes
    ///   it with `true` and has it dropped with `false`.
    @MainActor func changeSport(
        of leg: (handle: WorkoutSessionHandle, route: [CLLocation]),
        at boundary: Date,
        to next: (activity: SessionActivity, leg: OutingLeg),
        delegate: (any WorkoutSessionDelegate)?,
        expiringAfter deadline: (wait: @Sendable () async -> Void, late: @MainActor (WorkoutSessionHandle) -> Bool)
    ) async -> SportChange {
        var unsaved: (any Error)?
        do {
            let (handle, route) = leg
            try await Deadline.run({ try await handle.finish(at: boundary, route: route) }, expiringAfter: deadline.wait)
        } catch {
            unsaved = error
        }
        do {
            let opened = try await startSession(
                of: next.activity, at: boundary, leg: next.leg, delegate: delegate, expiringAfter: deadline
            )
            return SportChange(unsaved: unsaved, next: .success(opened))
        } catch {
            return SportChange(unsaved: unsaved, next: .failure(error))
        }
    }

    /// Open a session of `activity`, given up on once `deadline` passes.
    ///
    /// A session that opens after that is offered to `deadline.late`, which
    /// may still have a use for it: it measures from `date` all the same.
    /// Refused, it is dropped: nobody holds it, and the system would keep it
    /// running with no screen to stop it.
    @MainActor func startSession(
        of activity: SessionActivity,
        at date: Date,
        leg: OutingLeg?,
        delegate: (any WorkoutSessionDelegate)?,
        expiringAfter deadline: (wait: @Sendable () async -> Void, late: @MainActor (WorkoutSessionHandle) -> Bool)
    ) async throws -> WorkoutSessionHandle {
        let start = BoundedStart(late: deadline.late)
        do {
            return try await Deadline.run({ @MainActor in
                let handle = try await startSession(of: activity, at: date, leg: leg, delegate: delegate)
                start.opened(handle)
                return handle
            }, expiringAfter: deadline.wait)
        } catch let expired as Deadline.Expired {
            // Opened in the same instant the deadline passed: it is the leg.
            guard let handle = start.giveUp() else { throw expired }
            return handle
        }
    }
}

/// A start racing its deadline, settled on the main actor: the session is
/// handed to the caller, taken late or dropped, never left running unheld.
@MainActor private final class BoundedStart {
    private let late: @MainActor (WorkoutSessionHandle) -> Bool
    private var handle: WorkoutSessionHandle?
    private var isGivenUp = false

    init(late: @escaping @MainActor (WorkoutSessionHandle) -> Bool) {
        self.late = late
    }

    func opened(_ handle: WorkoutSessionHandle) {
        guard isGivenUp else { return self.handle = handle }
        guard !late(handle) else { return }
        FouleeLog.session.error("séance ouverte après son délai, abandonnée")
        handle.discard()
        handle.end()
    }

    /// The session if it opened in time, `nil` once the caller stops waiting.
    func giveUp() -> WorkoutSessionHandle? {
        isGivenUp = handle == nil
        return handle
    }
}
