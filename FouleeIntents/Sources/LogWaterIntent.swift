import AppIntents
import FouleeHealth
import FouleeDomain
@preconcurrency import HealthKit
import WidgetKit

/// Logs one glass of water to Apple Health. Declared once here and registered
/// by the app *and* the widget extension (`FouleeIntentsPackage`, #724): the
/// hydration widget's button runs it in the widget process, so the ring
/// updates instantly without opening the app; the app exposes it to Raccourcis
/// and Siri through `FouleeShortcuts`.
///
/// Undoable (#1060): a glass added by mistake from Siri, a widget or the
/// control is taken back out of Santé by the system's « Annuler ».
nonisolated public struct LogWaterIntent: AppIntent, UndoableIntent {
    public static var title: LocalizedStringResource { "J'ai bu un verre" }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    public static var description: IntentDescription {
        IntentDescription(
            "Enregistre un verre d'eau dans Santé.",
            categoryName: "Hydratation",
            searchKeywords: ["Eau", "Boire", "Hydratation"]
        )
    }

    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// The app and the widget extension, whose button runs it in place (#724).
    @available(iOS 27, *)
    public static var allowedExecutionTargets: ExecutionTargets { [.main, .widgetKitExtension] }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// It writes one glass and reads nothing, so it stays available on a
    /// locked phone (ADR 0013, D4), unlike « Où j'en suis aujourd'hui ».
    public static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = HKHealthStore()
        let glassML = WaterGlass.milliliters(from: SharedStore.read())
        // The widget process cannot show the authorization question: the app
        // asks it, so the intent only reads the answer.
        let (outcome, sample) = await WaterLog.logGlassSample(glassML, store: store, asksAccess: false)
        if let sample {
            await Self.refreshWater(store: store, changeML: glassML)
            await undoManager?.registerUndo(withTarget: WaterUndo.shared) { _ in
                Task { await WaterUndo.shared.takeBack(sample, milliliters: glassML) }
            }
        }
        return .result(dialog: IntentDialog(stringLiteral: outcome.dialog))
    }

    /// Refresh the shared snapshot so every surface shows the new total.
    /// Prefer HealthKit's own sum (it includes watch-logged water); fall back
    /// to the optimistic change when the store can't answer.
    static func refreshWater(store: HKHealthStore, changeML: Int) async {
        let previousML = SharedStore.read()?.waterML ?? 0
        let measuredML = await HealthKitTodaySums.sumIfAvailable(
            .dietaryWater, unit: .literUnit(with: .milli), store: store
        )
        SharedStore.updateWater(intakeML: measuredML.map { Int($0) } ?? max(0, previousML + changeML))
        // Targeted reload: only the hydration ring changed — don't spend the
        // other widgets' refresh budget.
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.hydration)
    }
}

/// What the system's « Annuler » calls back (#1060): `UndoManager` keeps a
/// reference to an object, and an intent is a value.
private final class WaterUndo: Sendable {
    static let shared = WaterUndo()

    func takeBack(_ sample: HKQuantitySample, milliliters: Int) async {
        let store = HKHealthStore()
        guard await WaterLog.remove(sample, store: store) else { return }
        await LogWaterIntent.refreshWater(store: store, changeML: -milliliters)
    }
}

/// The intents the app and the widget extension both run (#724). Each of them
/// lists this package, so the system finds the intents declared here in both
/// processes, under the same identifiers they always had.
public struct FouleeIntentsPackage: AppIntentsPackage {}
