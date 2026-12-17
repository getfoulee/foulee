import AppIntents
import FouleeDomain
@preconcurrency import HealthKit

/// « J'ai bu un verre » for Siri on the watch (issue #607). The phone's intent
/// of the same name writes to the phone's Santé; this one writes to the
/// watch's, without opening the app, through the hydration banner's own path,
/// and answers as the phone does (`WaterLogOutcome`, #724). Compiled into the
/// widget extension too, where the « J'ai bu » control runs it (#1327).
struct LogWaterIntent: AppIntent {
    static var title: LocalizedStringResource { "J'ai bu un verre" }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    static var description: IntentDescription { "Enregistre un verre d'eau dans Santé." }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// One glass written, nothing read: allowed on a locked watch (ADR 0013, D4).
    static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await WatchWaterLog.logGlass(store: HKHealthStore())
        return .result(dialog: IntentDialog(stringLiteral: outcome.dialog))
    }
}
