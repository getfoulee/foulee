import FouleeDomain
import Foundation

/// The Garmin outings Santé doesn't have yet (ADR 0009, D2; #479), as a
/// source of the résumé's sessions: all the résumé knows of Garmin.
nonisolated extension OtherSessionSource {
    static func garminPending(storage: SessionDataStorage = .app) -> OtherSessionSource {
        OtherSessionSource(
            sessions: { healthKit, window, now in
                let pending = GarminPendingOutingStore.remaining(
                    healthKitWorkouts: healthKit.map {
                        ActiveMinutes.WorkoutInterval(start: $0.startedAt, duration: $0.durationSeconds)
                    },
                    now: now,
                    storage: storage
                )
                return GarminPendingOutings.workouts(pending, startingIn: window)
            },
            route: { GarminPendingOutings.route(of: $0, in: GarminPendingOutingStore.read(from: storage)) }
        )
    }
}
