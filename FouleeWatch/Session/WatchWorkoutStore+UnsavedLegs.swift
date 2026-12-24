@preconcurrency import CoreLocation
import FouleeHealth
import Foundation

/// A leg whose session a change of sport ended without its workout reaching
/// Santé (#1576): its builder, and the boundary the leg ends at.
struct UnsavedLeg {
    let handle: WorkoutSessionHandle
    let end: Date
}

extension WatchWorkoutStore {
    /// Saves the legs a change of sport left unsaved, oldest first, when the
    /// outing ends. One that Santé still refuses stays, with those after it,
    /// for « Réessayer ».
    func saveUnsavedLegs(route: [CLLocation]) async throws {
        while let leg = unsavedLegs.first {
            try await bounded(Self.saveDeadline) { try await leg.handle.finishEnded(at: leg.end, route: route) }
            unsavedLegs.removeFirst()
        }
    }
}
