@preconcurrency import HealthKit
import os

/// Bridges `HKObserverQuery` to an `AsyncStream`: yields once per change to any
/// of `types` (and once shortly after starting, which also unsticks the very
/// first load, unless `skipsFirstCall`). Foreground-only — no
/// background-delivery entitlement needed. Drives
/// `HealthMetricsClient.observeChanges` so the Today dashboard updates live,
/// and `HealthWaterClient.observeWaterChanges`.
/// `nonisolated`: the observer handler runs on a HealthKit background queue.
///
/// Keeps only the newest change (#783): a burst of changes waiting for a
/// slow reader is one more read, not one per change.
nonisolated func healthChangeStream(
    store: HKHealthStore,
    types: [HKQuantityType],
    skipsFirstCall: Bool = false
) -> AsyncStream<Void> {
    AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let queries = types.map { type in
            // Each query calls once as it starts, with nothing changed.
            let started = OSAllocatedUnfairLock(initialState: !skipsFirstCall)
            return HKObserverQuery(sampleType: type, predicate: nil) { _, completion, _ in
                if started.withLock({ was in defer { was = true }; return was }) { continuation.yield(()) }
                completion()
            }
        }
        queries.forEach { store.execute($0) }
        continuation.onTermination = { _ in
            queries.forEach { store.stop($0) }
        }
    }
}
