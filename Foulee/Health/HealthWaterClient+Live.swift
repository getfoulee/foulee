import FouleeHealth
import FouleeDomain
import Foundation
import HealthKit

nonisolated private let waterType = HKQuantityType(.dietaryWater)
nonisolated private let milliliter = HKUnit.literUnit(with: .milli)

nonisolated extension HealthWaterClient {
    /// Real implementation on the store the three live clients share
    /// (`LiveHealthStore`): the glasses of the hydration card, the reads
    /// behind the Hydratation screen (issue #355), the delete behind
    /// « Annuler » (#354) and the Garmin watch's glasses (ADR 0009, D8).
    static let liveValue: HealthWaterClient = {
        let store = LiveHealthStore.store
        return HealthWaterClient(
            observeWaterChanges: {
                healthChangeStream(store: store, types: [waterType])
            },
            logWater: { milliliters in
                // The one write both devices share (#1067); the app asked
                // for access when it opened.
                let written = await WaterLog.logGlassSample(milliliters, store: store, asksAccess: false)
                guard let sample = written.sample else { throw WaterWriteError(outcome: written.outcome) }
                return sample.uuid
            },
            logSyncedWater: { milliliters, date, syncIdentifier in
                try await logWaterOnce(store: store, milliliters: milliliters, date: date, syncIdentifier: syncIdentifier)
            },
            deleteWater: { try await deleteWaterSample(store: store, id: $0) },
            todayWaterML: {
                let milliliters = try await HealthKitTodaySums.sum(.dietaryWater, unit: .literUnit(with: .milli), store: store)
                return Int(milliliters)
            },
            // Off the main actor (#1356): Santé answers over a synchronous round trip.
            waterWriteDenied: { await WaterLog.writeStatus(store: store) == .sharingDenied },
            waterToday: { try await waterSamplesToday(store: store) },
            waterSeries: { try await dailyWater(store: store, daysBack: $0) }
        )
    }()
}

/// Why a glass did not reach Santé: denied, never asked, or a failed save.
nonisolated private struct WaterWriteError: LocalizedError {
    let outcome: WaterLogOutcome

    var errorDescription: String? { "water not saved: \(outcome)" }
}

/// Today's `dietaryWater` samples, oldest first, from every source.
nonisolated func waterSamplesToday(store: HKHealthStore) async throws -> [WaterSample] {
    let start = Calendar.current.startOfDay(for: .now)
    let descriptor = HKSampleQueryDescriptor(
        predicates: [.quantitySample(
            type: waterType,
            predicate: HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
        )],
        sortDescriptors: [SortDescriptor(\.startDate, order: .forward)]
    )
    let own = HKSource.default().bundleIdentifier
    do {
        return try await descriptor.result(for: store).map {
            WaterSample(
                id: $0.uuid,
                date: $0.startDate,
                milliliters: Int($0.quantity.doubleValue(for: milliliter).rounded()),
                sourceName: $0.sourceRevision.source.name,
                // By bundle, not by name: another app may call itself Foulée.
                isOwn: $0.sourceRevision.source.bundleIdentifier == own
            )
        }
    } catch where isNoDataAvailable(error) {
        return []
    }
}

/// Daily `dietaryWater` totals over the last `daysBack` days, today included.
nonisolated func dailyWater(store: HKHealthStore, daysBack: Int) async throws -> [MetricPoint] {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    guard daysBack > 0,
          let start = calendar.date(byAdding: .day, value: -(daysBack - 1), to: today),
          let end = calendar.date(byAdding: .day, value: 1, to: today)
    else { return [] }
    return try await statisticsCollection(
        store: store,
        mapping: HKMetricMapping(type: waterType, unit: milliliter),
        start: start,
        end: end,
        interval: DateComponents(day: 1)
    )
}

/// Delete the one `dietaryWater` sample `id`, provided this app wrote it. A
/// sample that is already gone deletes nothing and is not an error: the glass
/// is not there either way.
///
/// HealthKit refuses to delete another app's samples anyway; the source in
/// the predicate says so here too (#1308), so a glass another app logged is
/// never matched, whatever id reaches this.
nonisolated func deleteWaterSample(store: HKHealthStore, id: UUID) async throws {
    let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
        HKQuery.predicateForObject(with: id),
        HKQuery.predicateForObjects(from: HKSource.default())
    ])
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        store.deleteObjects(of: waterType, predicate: predicate) { _, _, error in
            if let error {
                continuation.resume(throwing: error)
            } else {
                continuation.resume()
            }
        }
    }
}

/// Writes a glass at `date`, unless Santé already holds one with
/// `syncIdentifier`.
///
/// Looked up first rather than left to the sync version alone: HealthKit
/// documents that a *greater* version replaces the sample it finds, and says
/// nothing of an equal one. The identifier and its version still go in the
/// metadata, so Santé knows the glass by them too. Should reading water be
/// refused, the lookup finds nothing and the write goes ahead: a glass is then
/// at worst written again, never lost.
nonisolated func logWaterOnce(
    store: HKHealthStore,
    milliliters: Int,
    date: Date,
    syncIdentifier: String
) async throws {
    let existing = HKSampleQueryDescriptor(
        predicates: [.quantitySample(
            type: waterType,
            predicate: HKQuery.predicateForObjects(
                withMetadataKey: HKMetadataKeySyncIdentifier,
                allowedValues: [syncIdentifier]
            )
        )],
        sortDescriptors: [],
        limit: 1
    )
    do {
        guard try await existing.result(for: store).isEmpty else { return }
    } catch where isNoDataAvailable(error) {
        // Nothing matched: the glass is not there yet.
    }
    let sample = HKQuantitySample(
        type: waterType,
        quantity: HKQuantity(unit: milliliter, doubleValue: Double(milliliters)),
        start: date,
        end: date,
        metadata: [HKMetadataKeySyncIdentifier: syncIdentifier, HKMetadataKeySyncVersion: 1]
    )
    try await store.save(sample)
}
