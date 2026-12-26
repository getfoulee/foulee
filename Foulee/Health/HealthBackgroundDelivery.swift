import FouleeDomain
import Foundation
@preconcurrency import HealthKit
import os

/// Whether the app is in the foreground (#1477). An `HKObserverQuery` fires
/// in the foreground too, and there the home already reads the day and
/// publishes it: the observers then leave the snapshot alone, instead of
/// reading Santé and reloading the widgets a second time for the same batch.
/// Set by `RootView` from the scene phase.
nonisolated enum ForegroundPresence {
    private static let active = OSAllocatedUnfairLock(initialState: false)

    static var isActive: Bool { active.withLock { $0 } }

    static func update(isActive: Bool) {
        active.withLock { $0 = isActive }
    }
}

/// The Santé observers, each registered once per process and only once the
/// authorisation was asked for its type (#1585).
///
/// `bootstrap()` runs on every Today-tab appearance, and a second
/// `HKObserverQuery` on the long-lived store would fire the handler twice
/// for one sample. But the first call comes at process start, before the
/// onboarding's Santé sheet on a new install: a delivery asked for then is
/// refused and an observer started then dies with an authorisation error.
/// So a type Santé says was not asked for is left alone, and the call that
/// follows the sheet registers it.
///
/// When Santé will not say (the iPhone locked, its database closed), the
/// type is registered all the same (#1719): the process may live for hours
/// behind a locked screen, and without an observer no delivery refreshes the
/// widgets. Should Santé later say the type was never asked for, that
/// observer died with the authorisation error, and the call after the sheet
/// starts it again.
actor HealthObserverRegistration {
    /// What registering needs from Santé, as closures so the order of the
    /// calls is tested without it.
    nonisolated struct System: Sendable {
        /// Whether the authorisation was already asked for this type; `nil`
        /// when Santé would not say.
        var wasAsked: @Sendable (HealthWake) async -> Bool?
        /// Ask iOS to wake the app for this type; `false` when refused.
        var enableDelivery: @Sendable (HealthWake) async -> Bool
        /// Start the observer of this type.
        var observe: @Sendable (HealthWake) -> Void
    }

    private static let types: [HealthWake] = [.steps, .water, .workouts]

    private var registering: HealthWake = []
    private var delivered: HealthWake = []
    private var observed: HealthWake = []
    /// Registered without knowing whether the authorisation was asked.
    private var unconfirmed: HealthWake = []

    /// Register what is not yet: the observer once, the delivery until iOS
    /// accepts it. Safe to call as often as the app likes.
    func register(with system: System) async {
        for type in Self.types where !registering.contains(type) {
            // Claimed before the first await: two calls overlap at launch.
            registering.insert(type)
            defer { registering.remove(type) }
            switch await system.wasAsked(type) {
            case true?:
                unconfirmed.remove(type)
            case false?:
                if unconfirmed.contains(type) {
                    unconfirmed.remove(type)
                    delivered.remove(type)
                    observed.remove(type)
                }
                continue
            case nil:
                if !observed.contains(type) { unconfirmed.insert(type) }
            }
            if !delivered.contains(type), await system.enableDelivery(type) { delivered.insert(type) }
            if !observed.contains(type) {
                observed.insert(type)
                system.observe(type)
            }
        }
    }
}

nonisolated private extension HealthWake {
    /// The Santé type an observer wake stands for, and how often iOS may
    /// deliver it. Steps are clamped to hourly by iOS; water and workouts
    /// deliver at once, so drinking (even from the watch) or finishing a walk
    /// updates the iPhone widgets within seconds.
    var delivery: (type: HKSampleType, frequency: HKUpdateFrequency)? {
        switch self {
        case .steps: (HKQuantityType(.stepCount), .hourly)
        case .water: (HKQuantityType(.dietaryWater), .immediate)
        case .workouts: (HKWorkoutType.workoutType(), .immediate)
        default: nil
        }
    }

    /// The wakes of a pass, for the log.
    var logNames: String {
        let names: [(HealthWake, String)] = [
            (.steps, "pas"), (.water, "eau"), (.workouts, "séances"),
            (.refresh, "rafraîchissement"), (.garmin, "Garmin")
        ]
        return names.filter { contains($0.0) }.map(\.1).joined(separator: ", ")
    }
}

/// Every wake that refreshes the widgets' snapshot from Santé, one pass at a
/// time (`MergedPasses`), each given up on after `HealthWake.deadline`.
nonisolated enum HealthWakes {
    private static let registration = HealthObserverRegistration()

    private static let passes = MergedPasses<HealthWake>(expiringAfter: Deadline.after(HealthWake.deadline)) { kinds in
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let start = Date.now
        await HealthWakePass(reads: .live(store: HKHealthStore())).run(kinds)
        // What woke the app only: never a value.
        let names = kinds.logNames
        let seconds = Date.now.timeIntervalSince(start)
        guard !Task.isCancelled else {
            FouleeLog.background.error("passage Santé (\(names, privacy: .public)) : temps écoulé, abandonné")
            return
        }
        FouleeLog.background.notice(
            "passage Santé (\(names, privacy: .public)) : terminé en \(seconds, format: .fixed(precision: 1), privacy: .public) s"
        )
    }

    /// Ask for a pass over `kinds` and wait for it: it joins the pass in
    /// flight or the next one.
    static func wake(_ kinds: HealthWake) async {
        await passes.wake(kinds: kinds)
    }

    /// The live `HealthMetricsClient.enableBackgroundDelivery`: register for
    /// Health background updates, so the rings move during the day even if
    /// the user never opens the app.
    static func enableBackgroundDelivery(store: HKHealthStore) -> @Sendable () async -> Void {
        {
            guard HKHealthStore.isHealthDataAvailable() else { return }
            await registration.register(with: HealthObserverRegistration.System(
                wasAsked: { wake in
                    guard let type = wake.delivery?.type else { return false }
                    let status = await FouleeLog.background.fallback("état de l'autorisation Santé") {
                        try await store.statusForAuthorizationRequest(toShare: [], read: [type])
                    }
                    return status.map { $0 == .unnecessary }
                },
                enableDelivery: { wake in
                    guard let (type, frequency) = wake.delivery else { return false }
                    return await FouleeLog.background.fallback("observateur \(type.identifier) : livraison refusée") {
                        try await store.enableBackgroundDelivery(for: type, frequency: frequency)
                    } != nil
                },
                observe: { wake in
                    guard let type = wake.delivery?.type else { return }
                    store.execute(observer(of: wake, for: type))
                    FouleeLog.background.info("observateur \(type.identifier, privacy: .public) enregistré")
                }
            ))
        }
    }

    /// The observer behind one delivered type: each wake joins the pass in
    /// flight or the next one, and hands Santé its completion handler back
    /// once that pass is over. Every wake is logged under
    /// `FouleeLog.background` (#612).
    private static func observer(of wake: HealthWake, for type: HKSampleType) -> HKObserverQuery {
        // The type identifier only: never a value, never a sample.
        let name = type.identifier
        return HKObserverQuery(sampleType: type, predicate: nil) { _, completionHandler, error in
            let done = UncheckedSendableBox(completionHandler)
            if let error {
                FouleeLog.background.error(
                    "observateur \(name, privacy: .public) : erreur : \(error.localizedDescription, privacy: .public)"
                )
                done.value()
                return
            }
            FouleeLog.background.notice("observateur \(name, privacy: .public) : réveil")
            let start = Date.now
            Task {
                // iOS throttles or stops background delivery if the handler
                // isn't called: the pass is bounded, and so is this wait.
                await HealthWakes.wake(wake)
                let seconds = Date.now.timeIntervalSince(start)
                FouleeLog.background.notice(
                    "observateur \(name, privacy: .public) : terminé en \(seconds, format: .fixed(precision: 1), privacy: .public) s"
                )
                done.value()
            }
        }
    }
}
