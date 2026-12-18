import AppIntents
import FouleeIntents
import FouleeLiveActivityModel

/// The intents this process runs from FouleeIntents (#724), registered under
/// the identifiers they had when the app compiled them itself, and the Live
/// Activity's « Pause » / « Reprendre » (#1317), which run here too.
struct FouleeAppIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [FouleeIntentsPackage.self, OutingPauseIntentsPackage.self] }
}
