import Dependencies
import FouleeDomain
import Foundation
import HealthKit

/// The heart rate of the iPhone's outing (#1222), as Santé receives it.
///
/// The iPhone has no sensor of its own. During a workout session, iOS reads a
/// strap, an armband or earphones paired in its Bluetooth settings and saves
/// what they measure: Foulée reads that, with the permission it already has.
/// No Bluetooth of its own, no pairing screen, and nothing written twice.
nonisolated struct LiveHeartRateClient: Sendable {
    /// Every reading taken since `start`, as it comes. Silent without a
    /// sensor.
    var readings: @Sendable (_ start: Date) -> AsyncStream<HeartRateReading>
}

nonisolated extension LiveHeartRateClient: DependencyKey {
    static let liveValue = LiveHeartRateClient { start in
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let listening = Task {
                while !Task.isCancelled {
                    await FouleeLog.session.fallback("fréquence cardiaque en direct") {
                        for try await reading in newestReadings(since: start) { continuation.yield(reading) }
                    }
                    // Santé closes the query when it cannot be read, as it
                    // may with the iPhone locked: asked again a little later.
                    try? await Task.sleep(for: .seconds(30))
                }
            }
            continuation.onTermination = { _ in listening.cancel() }
        }
    }

    static let testValue = LiveHeartRateClient { _ in AsyncStream { $0.finish() } }
    static let previewValue = testValue

    /// The newest reading of each delivery.
    private static func newestReadings(since start: Date) -> some AsyncSequence<HeartRateReading, any Error> {
        let query = HKAnchoredObjectQueryDescriptor(
            predicates: [.quantitySample(
                type: HKQuantityType(.heartRate),
                predicate: HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
            )],
            anchor: nil
        )
        return query.results(for: LiveHealthStore.store).compactMap { result in
            result.addedSamples.max { $0.endDate < $1.endDate }.map { sample in
                HeartRateReading(
                    date: sample.endDate,
                    bpm: Int(sample.quantity.doubleValue(for: HKUnit(from: "count/min")).rounded())
                )
            }
        }
    }
}

nonisolated extension DependencyValues {
    var liveHeartRate: LiveHeartRateClient {
        get { self[LiveHeartRateClient.self] }
        set { self[LiveHeartRateClient.self] = newValue }
    }
}
