import FouleeDomain
import FouleeHealth
import Foundation
import HealthKit

/// « Supprimer la séance » in Santé: the workouts, then the measures Foulée
/// wrote during them (#1145), so that a session started by mistake leaves no
/// energy nor distance in the day's totals.
///
/// Santé lets an app delete only what it wrote, and asks a write permission
/// for each type first. The iPhone asks it here and nowhere else, for the
/// types it has something to remove from: a session whose measures Santé
/// credits to the watch itself asks nothing. A refusal, or a measure that
/// will not go, never keeps the session from being deleted.
///
/// Closures over HealthKit, so that a test can tell what is asked and when.
nonisolated struct WorkoutRemoval: Sendable {
    /// The measures Foulée wrote during these workouts.
    var measures: @Sendable (_ ids: [UUID]) async -> [HKSample]
    var authorize: @Sendable (_ types: Set<HKSampleType>) async throws -> Void
    var deleteWorkouts: @Sendable (_ ids: [UUID]) async throws -> Void
    var deleteMeasures: @Sendable (_ measures: [HKSample]) async throws -> Void

    /// Throws only when Santé kept the workouts.
    func callAsFunction(_ ids: [UUID]) async throws {
        // Read first: a deleted workout no longer says which measures are its.
        let written = Dictionary(grouping: await measures(ids), by: \.sampleType)
        if !written.isEmpty {
            _ = await FouleeLog.session.fallback("autorisation de retirer les mesures") { try await authorize(Set(written.keys)) }
        }
        try await deleteWorkouts(ids)
        // Type by type: one that is refused does not keep the others.
        for samples in written.values {
            _ = await FouleeLog.session.fallback("mesures de la séance gardées par Santé") { try await deleteMeasures(samples) }
        }
    }
}

nonisolated extension WorkoutRemoval {
    static func live(store: HKHealthStore) -> WorkoutRemoval {
        WorkoutRemoval(
            measures: { ids in await writtenMeasures(of: ids, in: store) },
            authorize: { try await store.requestAuthorization(toShare: $0, read: []) },
            deleteWorkouts: { ids in
                let predicate = HKQuery.predicateForObjects(with: Set(ids))
                _ = try await store.deleteObjects(of: HKObjectType.workoutType(), predicate: predicate)
            },
            deleteMeasures: { try await store.delete($0) }
        )
    }

    /// What a session adds to the totals: steps, distance, energy, heart rate.
    static let measureTypes: [HKQuantityType] =
        [HKQuantityType(.stepCount), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)]
        + Set(SportID.allCases.flatMap(\.distanceTypeIdentifiers)).map { HKQuantityType($0) }

    /// The samples Santé ties to the workouts, those written by Foulée only.
    /// A type that cannot be read counts for nothing.
    private static func writtenMeasures(of ids: [UUID], in store: HKHealthStore) async -> [HKSample] {
        let workouts = await FouleeLog.session.fallback("séance à supprimer illisible") {
            try await HKSampleQueryDescriptor(
                predicates: [.workout(HKQuery.predicateForObjects(with: Set(ids)))], sortDescriptors: []
            ).result(for: store)
        }
        var written: [HKSample] = []
        for workout in workouts ?? [] {
            for type in measureTypes {
                let samples = try? await HKSampleQueryDescriptor(
                    predicates: [.quantitySample(type: type, predicate: HKQuery.predicateForObjects(from: workout))], sortDescriptors: []
                ).result(for: store)
                written += (samples ?? []).filter { $0.sourceRevision.source.isFoulee }
            }
        }
        return written
    }
}

nonisolated extension HKSource {
    /// Foulée, on the iPhone or on the Apple Watch.
    var isFoulee: Bool { bundleIdentifier.hasPrefix("com.eno33.foulee") }
}
