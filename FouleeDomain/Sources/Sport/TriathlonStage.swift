import Foundation

/// Where a triathlon stands (#754): the swim, the first transition, the ride,
/// the second transition, the run, in that order.
///
/// Each stage is a `HKWorkoutActivity` of the one `swimBikeRun` workout: the
/// watch ends the stage in flight and begins the next one when the wearer taps
/// « Suivant ». A transition is timed and saved as such, like the Exercice
/// app's; it has no discipline of its own.
nonisolated public enum TriathlonStage: Int, CaseIterable, Sendable {
    case swim
    case firstTransition
    case bike
    case secondTransition
    case run

    /// The stage after this one, `nil` for the run.
    public var next: TriathlonStage? { Self(rawValue: rawValue + 1) }

    /// The stage a session is at once `count` activities have begun in it:
    /// how a triathlon picked up after a relaunch finds its place. `nil`
    /// before the first, or past the last.
    public init?(activitiesBegun count: Int) {
        self.init(rawValue: count - 1)
    }

    /// The discipline, recorded and shown as that sport; `nil` for a
    /// transition. The swim is in open water (owner's choice).
    public var activity: SessionActivity? {
        switch self {
        case .swim: .openWaterSwimming
        case .bike: .cycling
        case .run: .running
        case .firstTransition, .secondTransition: nil
        }
    }

    public var isTransition: Bool { activity == nil }

    /// « Natation », « Transition 1 », « Vélo », « Transition 2 », « Course ».
    public var label: String {
        switch self {
        case .swim: kitText("Natation")
        case .firstTransition: kitText("Transition 1")
        case .bike: kitText("Vélo")
        case .secondTransition: kitText("Transition 2")
        case .run: kitText("Course")
        }
    }
}
