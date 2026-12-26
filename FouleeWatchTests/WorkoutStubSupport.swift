import FouleeDomain
import Foundation
import HealthKit

struct StubError: LocalizedError {
    var errorDescription: String? { "boom" }
}

/// A wait that never ends, with no clock behind it: a cancelled task leaves it.
@Sendable func never() async {
    let silence = AsyncStream<Never> { _ in }
    for await _ in silence {}
}

/// What a stub session left running says about itself (issue #554): a
/// `RecoveredWorkoutSession` without its handle, which the stub makes.
struct RecoverableSession {
    var activity: SessionActivity
    var startedAt: Date
    var leg: OutingLeg?
    var elapsed: TimeInterval
    var isPaused = false
    var activitiesBegun = 0
    var segments: [DateInterval] = []
    var pool: PoolLength?
}

extension Elevation {
    /// The climb a stub leg was stamped with, read back from the metadata
    /// `Elevation.metadata` writes.
    init(metadata: [String: Any]) {
        func metres(_ key: String) -> Double {
            (metadata[key] as? HKQuantity)?.doubleValue(for: .meter()) ?? 0
        }
        self.init(ascent: metres(HKMetadataKeyElevationAscended), descent: metres(HKMetadataKeyElevationDescended))
    }
}
