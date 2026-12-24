import FouleeDomain
import FouleeHealth
@preconcurrency import HealthKit

/// The watch home's only contact with Santé (#789): today's sums, the water
/// observer, the glass it writes and the authorization they need.
///
/// A struct of closures, like `WorkoutEngine` for the session, so
/// `WatchTodayStore` is driven by a fake in tests: its reads, its denial and
/// its failed saves are otherwise reachable only on a wrist.
nonisolated struct WatchDayHealth: Sendable {
    var isAvailable: @MainActor () -> Bool
    /// Raises the authorization question. The live one asks once per process
    /// (#1067): once answered, asking again changes nothing and costs a round
    /// trip to Santé.
    var requestAccess: @MainActor () async -> Void
    /// The user explicitly refused writing `dietaryWater`. Read denial is not
    /// detectable (queries just return zeros, by HealthKit design). Async:
    /// Santé answers off the main actor (#1356).
    var waterWriteDenied: @MainActor () async -> Bool
    /// Today's total of a metric, or nil when HealthKit can't answer.
    var sumToday: @MainActor (_ metric: MetricID) async -> Double?
    /// Today's water in millilitres, or nil when HealthKit can't answer.
    var waterToday: @MainActor () async -> Double?
    /// Writes one glass now, without asking for access first.
    var logGlass: @MainActor (_ milliliters: Int) async -> WaterLogOutcome
    /// Takes back the last glass `logGlass` wrote (#1327); false when there is
    /// none, or Santé refused.
    var removeLastGlass: @MainActor () async -> Bool
    /// Registers `onChange` for every change to `dietaryWater` in Santé,
    /// including water synced in from the iPhone. Never removed.
    var observeWater: @MainActor (_ onChange: @escaping @Sendable () -> Void) -> Void
}

extension WatchDayHealth {
    /// The real one: one `HKHealthStore` and one authorization request for
    /// the whole process.
    static let live: WatchDayHealth = {
        let store = HKHealthStore()
        let access = AccessOnce()
        let lastGlass = LastGlass()
        let waterType = HKQuantityType(.dietaryWater)
        // A walk's and a run's types ride along, so the first « Démarrer »
        // raises no second sheet: they are what a new install starts. Any
        // other sport still asks at its first start (#757).
        let outing = WatchWorkoutStore.authorizationTypes(for: .walking, hydration: true)
        let readTypes = Set<HKObjectType>(MetricID.allCases.map(\.quantityType)).union(outing.read)
        return WatchDayHealth(
            isAvailable: { HKHealthStore.isHealthDataAvailable() },
            requestAccess: {
                guard !access.requested else { return }
                access.requested = true
                _ = try? await store.requestAuthorization(toShare: outing.write, read: readTypes)
                // Then Position and Mouvements, here at home rather than at
                // the first outing's start (#1332). Not awaited: a question
                // left unanswered must not hold today's figures.
                Task { await WatchDayHealth.askSessionAccess() }
            },
            waterWriteDenied: { await WaterLog.writeStatus(store: store) == .sharingDenied },
            sumToday: { metric in await HealthKitTodaySums.sumIfAvailable(metric, store: store) },
            waterToday: {
                await HealthKitTodaySums.sumIfAvailable(.dietaryWater, unit: .literUnit(with: .milli), store: store)
            },
            // The one write both devices share (#1067).
            logGlass: { milliliters in
                let written = await WaterLog.logGlassSample(milliliters, store: store, asksAccess: false)
                lastGlass.sample = written.sample
                return written.outcome
            },
            removeLastGlass: {
                guard let sample = lastGlass.sample else { return false }
                lastGlass.sample = nil
                return await WaterLog.remove(sample, store: store)
            },
            observeWater: { onChange in
                let query = HKObserverQuery(sampleType: waterType, predicate: nil) { _, completion, _ in
                    onChange()
                    completion()
                }
                store.execute(query)
            }
        )
    }()

    /// The position for the route and the motion for the sport's detection
    /// and the climb, each asked only if never answered: an outing's start
    /// then asks nothing, and its first minutes are recorded.
    @MainActor private static func askSessionAccess() async {
        _ = await RouteRecorder.shared.requestAuthorization()
        _ = await MotionActivityClient.live().requestAccess()
    }
}

/// Whether Santé was already asked in this process.
private final class AccessOnce {
    var requested = false
}

/// The glass « Annuler » would take back (#1327): Santé deletes a sample, not
/// an amount, and only one this app wrote.
private final class LastGlass {
    var sample: HKQuantitySample?
}
