import AppIntents
import Foundation

/// What a pause or a resume asked from outside the app did (#1317).
nonisolated public enum OutingPauseOutcome: Equatable, Sendable {
    /// The outing paused or resumed.
    case changed
    /// It already stood as asked: paused when asked to pause.
    case unchanged
    /// It cannot be paused from here: a Garmin watch takes no such command.
    case unavailable
}

/// An outing the Lock Screen's button and Siri can pause (#1317): the one the
/// iPhone records, or the one the Apple Watch records and the iPhone mirrors.
@MainActor
public protocol PausableOuting: AnyObject {
    /// Pause (`true`) or resume (`false`); `nil` when there is no outing here.
    func setPaused(_ paused: Bool) async -> OutingPauseOutcome?
}

/// Where `PauseOutingIntent` and `ResumeOutingIntent` find the outing (#1317).
///
/// The intents are declared here, in the module the Live Activity extension
/// links, so its buttons can name them; but a `LiveActivityIntent` runs in the
/// app, which registers its outings at launch and at each start. The
/// extension registers none: it never runs them.
@MainActor
public final class OutingPauseControl {
    public static let shared = OutingPauseControl()

    /// Held weakly: a finished screen's store goes with its screen.
    private var outings: [WeakOuting] = []

    public init() {}

    public func register(_ outing: any PausableOuting) {
        outings.removeAll { $0.outing == nil || $0.outing === outing }
        outings.append(WeakOuting(outing: outing))
    }

    /// Asked of the outings newest first: the iPhone's own, registered at its
    /// start, before the mirror registered at launch. `nil` when none has an
    /// outing under way.
    public func setPaused(_ paused: Bool) async -> OutingPauseOutcome? {
        for entry in outings.reversed() {
            guard let outing = entry.outing else { continue }
            if let outcome = await outing.setPaused(paused) { return outcome }
        }
        return nil
    }

    /// What Siri answers. Words of the README glossary: « séance » for any
    /// recorded workout, « Reprendre » after a pause.
    static func dialog(for outcome: OutingPauseOutcome?, pausing: Bool) -> IntentDialog {
        switch outcome {
        case .changed: pausing ? "Ta séance est en pause." : "Ta séance reprend."
        case .unchanged: pausing ? "Ta séance est déjà en pause." : "Ta séance n'est pas en pause."
        case .unavailable: "Mets ta séance en pause depuis ta Garmin."
        case nil: "Aucune séance en cours."
        }
    }

    private struct WeakOuting {
        weak var outing: (any PausableOuting)?
    }
}

/// « Mettre en pause » from the Lock Screen, the Dynamic Island, Siri and
/// Raccourcis (#1317), without unlocking the iPhone. Stopping stays in the
/// app, behind its hold-to-stop gesture.
nonisolated public struct PauseOutingIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource { "Mettre ma séance en pause" }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    public static var description: IntentDescription {
        IntentDescription(
            "Met en pause la séance en cours, sans déverrouiller l'iPhone.",
            categoryName: "Séance",
            searchKeywords: ["Pause", "Séance", "Sortie", "Feu rouge"]
        )
    }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// The app alone: it holds the outing.
    @available(iOS 27, *)
    public static var allowedExecutionTargets: ExecutionTargets { .main }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// The whole point is not to unlock: it reads nothing and writes no data.
    public static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await OutingPauseControl.shared.setPaused(true)
        return .result(dialog: OutingPauseControl.dialog(for: outcome, pausing: true))
    }
}

/// « Reprendre », the same way back (#1317).
nonisolated public struct ResumeOutingIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource { "Reprendre ma séance" }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    public static var description: IntentDescription {
        IntentDescription(
            "Reprend la séance en pause, sans déverrouiller l'iPhone.",
            categoryName: "Séance",
            searchKeywords: ["Reprendre", "Séance", "Sortie"]
        )
    }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    @available(iOS 27, *)
    public static var allowedExecutionTargets: ExecutionTargets { .main }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    public static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await OutingPauseControl.shared.setPaused(false)
        return .result(dialog: OutingPauseControl.dialog(for: outcome, pausing: false))
    }
}

/// The intents the app and the Live Activity extension both declare: each
/// lists this package, the extension to draw the buttons, the app to run them.
public struct OutingPauseIntentsPackage: AppIntentsPackage {}
