@preconcurrency import CoreLocation
import FouleeDomain
import Foundation

// MARK: - Changing sport

nonisolated public extension WorkoutEngine {
    /// How a change of sport went.
    enum SportChange: Sendable {
        /// The leg before is saved, and `next` records the new sport from the
        /// boundary on.
        case changed(next: WorkoutSessionHandle)
        /// The leg before could not be saved. Its builder is still alive, so
        /// finishing the outing can try again; nothing was opened.
        case notClosed(any Error)
        /// The leg before is saved, but the next one could not open: nothing
        /// more is recorded until the outing ends.
        case notOpened(any Error)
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
    /// **A failure never costs what came before**: the leg in flight is saved
    /// before the next one is tried.
    /// - Parameter next: the sport from `boundary` on, and the leg it is
    ///   stamped as (#316).
    @MainActor func changeSport(
        of handle: WorkoutSessionHandle,
        at boundary: Date,
        route: [CLLocation],
        to next: (activity: SessionActivity, leg: OutingLeg),
        delegate: (any WorkoutSessionDelegate)?
    ) async -> SportChange {
        do {
            try await handle.finish(at: boundary, route: route)
        } catch {
            return .notClosed(error)
        }
        do {
            let next = try await startSession(of: next.activity, at: boundary, leg: next.leg, delegate: delegate)
            return .changed(next: next)
        } catch {
            return .notOpened(error)
        }
    }
}
