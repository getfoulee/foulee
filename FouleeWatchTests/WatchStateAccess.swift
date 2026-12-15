import FouleeDomain
@testable import FouleeWatch

/// What a state holds, for `try #require` (#1076): `nil` in any other state.
extension WatchWorkoutStore.State {
    var activeMetrics: WatchWorkoutMetrics? {
        if case .active(let metrics) = self { metrics } else { nil }
    }

    var ended: (metrics: WatchWorkoutMetrics, saveFailed: Bool)? {
        if case .ended(let metrics, let saveFailed) = self { (metrics, saveFailed) } else { nil }
    }
}
