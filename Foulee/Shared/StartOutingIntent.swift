import AppIntents
import FouleeDomain
import Foundation
import Observation

/// « Commencer une séance » for Siri, Raccourcis and Spotlight (issue #604),
/// and the Control Center and Action button control (#606). Opens Foulée and
/// starts the outing the way the home button does: the intent only hands the
/// request to the home, which owns the session. Compiled into the widget
/// extension too, so the control can name it; being a foreground intent, the
/// system still runs it in the app.
///
/// Not in FouleeIntents with `LogWaterIntent` (#724): Siri's training of the
/// App Shortcut phrases « Commence une \(sport) avec Foulée » only resolves a
/// parameter whose `AppEnum` the app declares itself.
struct StartOutingIntent: AppIntent {
    static var title: LocalizedStringResource { "Commencer une séance" }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    static var description: IntentDescription {
        IntentDescription(
            "Ouvre Foulée et démarre une séance.",
            categoryName: "Séance",
            searchKeywords: ["Marche", "Course", "Footing", "Balade", "Randonnée", "Renfo", "Yoga", "Rameur", "Tapis"]
        )
    }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    static var supportedModes: IntentModes { .foreground }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// The app alone, even from the control (#1060): the app owns the session.
    @available(iOS 27, *)
    static var allowedExecutionTargets: ExecutionTargets { .main }

    /// Left empty, the last sport starts, as on the home button (#743).
    @Parameter(title: "Sport")
    var activity: OutingActivity?

    init() {}

    init(activity: OutingActivity?) {
        self.activity = activity
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        SessionStartRouter.shared.start(activity?.activity, at: .now)
        return .result()
    }
}

/// The sport as Raccourcis lists it and Siri hears it.
///
/// Built on `SportID` (#747): every case but « Dernier sport » carries the raw
/// value of the sport it names, so a shortcut saved before a sport was added
/// keeps its value, and a test demands a case for every sport the iPhone
/// records (an indoor ride is the watch's).
/// The titles stay literals: the AppIntents metadata is read at build time.
nonisolated enum OutingActivity: String, AppEnum {
    case walking
    case running
    // The raw value stays: shortcuts saved with it must keep working.
    case automatic
    case hiking
    case trailRunning
    case strength
    case hiit
    case yoga
    case rowing
    case elliptical
    case indoorRunning
    case cycling

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Sport" }

    /// The synonyms are the sports' feminine nouns, so that « Commence une
    /// séance de yoga » reads as a sentence where « une yoga » would not.
    static var caseDisplayRepresentations: [OutingActivity: DisplayRepresentation] {
        [
            .walking: DisplayRepresentation(title: "Marche"),
            .running: DisplayRepresentation(title: "Course"),
            .automatic: DisplayRepresentation(
                title: "Dernier sport",
                subtitle: "Le sport de ta dernière séance"
            ),
            .hiking: DisplayRepresentation(title: "Randonnée", synonyms: ["rando"]),
            .trailRunning: DisplayRepresentation(title: "Trail", synonyms: ["course en trail"]),
            .strength: DisplayRepresentation(title: "Renfo", synonyms: ["séance de renfo", "musculation"]),
            .hiit: DisplayRepresentation(title: "HIIT", synonyms: ["séance de HIIT"]),
            .yoga: DisplayRepresentation(title: "Yoga", synonyms: ["séance de yoga"]),
            .rowing: DisplayRepresentation(title: "Rameur", synonyms: ["séance de rameur"]),
            .elliptical: DisplayRepresentation(title: "Elliptique", synonyms: ["séance d'elliptique"]),
            .indoorRunning: DisplayRepresentation(title: "Tapis", synonyms: ["course sur tapis"]),
            .cycling: DisplayRepresentation(title: "Vélo", synonyms: ["sortie à vélo"])
        ]
    }

    /// The sport this names; `nil` for « Dernier sport », which the home
    /// resolves as « Démarrer » does (#743).
    var activity: SessionActivity? {
        SessionActivity(rawValue: rawValue)
    }
}

/// A start asked for by a shortcut, carried to the home that presents the
/// session — the intent runs before any screen may be mounted.
nonisolated struct SessionStartRequest: Equatable {
    /// `nil` when the shortcut named no sport: the last sport starts.
    let activity: SessionActivity?
    /// When the shortcut ran: a start that waited too long for the home is
    /// dropped rather than made by surprise.
    let askedAt: Date
}

@Observable
final class SessionStartRouter {
    static let shared = SessionStartRouter()

    private(set) var pending: SessionStartRequest?

    func start(_ activity: SessionActivity?, at now: Date) {
        pending = SessionStartRequest(activity: activity, askedAt: now)
    }

    /// Read and clear, so a rebuild of the home does not start twice.
    func take() -> SessionStartRequest? {
        guard let request = pending else { return nil }
        pending = nil
        return request
    }
}
