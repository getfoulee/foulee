import FouleeDomain
import Foundation
@preconcurrency import HealthKit

/// One glass of water written to Santé, the same way by the phone's intent and
/// the watch's (issues #607, #724). What each device does around it — where
/// its glass size comes from, what it refreshes afterwards — stays with it.
nonisolated public enum WaterLog {
    /// Writes `milliliters` of water now.
    ///
    /// - Parameter asksAccess: whether to raise the authorization prompt first.
    ///   The watch does, from its own screen; the phone leaves it to the app,
    ///   since its widget process cannot show the question.
    public static func logGlass(
        _ milliliters: Int,
        store: HKHealthStore,
        asksAccess: Bool
    ) async -> WaterLogOutcome {
        await logGlassSample(milliliters, store: store, asksAccess: asksAccess).outcome
    }

    /// The same, with the sample written, so the phone's intent can take it
    /// back (#1060); `nil` when nothing was written.
    public static func logGlassSample(
        _ milliliters: Int,
        store: HKHealthStore,
        asksAccess: Bool
    ) async -> (outcome: WaterLogOutcome, sample: HKQuantitySample?) {
        guard HKHealthStore.isHealthDataAvailable() else { return (.unavailable, nil) }
        let waterType = HKQuantityType(.dietaryWater)
        if asksAccess {
            _ = try? await store.requestAuthorization(toShare: [waterType], read: [waterType])
        }
        // A denied write is said, not swallowed: the widget button would
        // otherwise look broken.
        switch await writeStatus(store: store) {
        case .sharingDenied: return (.denied, nil)
        case .notDetermined: return (.notDetermined, nil)
        default: break
        }
        let sample = HKQuantitySample(
            type: waterType,
            quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: Double(milliliters)),
            start: .now,
            end: .now
        )
        do {
            try await store.save(sample)
        } catch {
            // The cause stays in the diagnostics (#1449): a locked device and
            // a HealthKit error otherwise look the same.
            FouleeLog.background.error("verre non inscrit : \(error.localizedDescription, privacy: .public)")
            return (.failed, nil)
        }
        return (.logged(milliliters: milliliters), sample)
    }

    /// Santé's answer for writing water. `@concurrent` (#1356): the call is a
    /// synchronous round trip to `healthd`, which can take longer than the
    /// watchdog allows while a workout saves; on the main actor it froze the
    /// watch, at launch as mid-outing.
    @concurrent
    public static func writeStatus(store: HKHealthStore) async -> HKAuthorizationStatus {
        store.authorizationStatus(for: HKQuantityType(.dietaryWater))
    }

    /// Takes back a glass this app wrote (#1060). Santé only lets an app
    /// delete its own samples, so nothing else can go.
    public static func remove(_ sample: HKQuantitySample, store: HKHealthStore) async -> Bool {
        (try? await store.delete(sample)) != nil
    }
}
