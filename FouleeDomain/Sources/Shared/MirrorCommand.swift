import Foundation

/// What the phone can ask the wrist to do during a mirrored session
/// (issue #282).
///
/// **A remote control, not a second engine.** The watch owns the session — it
/// is the only device HealthKit lets mirror — so everything here is a request
/// the wrist carries out, never something the phone does itself.
///
/// The list stays short: stop, pause and resume (#1049), the wrist's own
/// controls. A watch from before the pause ignores a command it cannot
/// decode, so a new phone never breaks an old wrist.
nonisolated public enum MirrorCommand: String, Codable, Sendable {
    /// End the outing, save it, and show the recap — the whole of
    /// `WatchWorkoutStore.stop()`.
    ///
    /// Deliberately not « end the session ». `stop()` closes the leg in flight,
    /// folds the outing's figures, tells the phone it is over, ends collection,
    /// saves, and keeps the builder alive for « Réessayer » if the save fails.
    /// Ending the session from the phone's side would skip all of that and
    /// leave the wrist holding an outing nobody finished.
    case stop
    /// Pause the session, as the wrist's « Pause » does (#1049).
    case pause
    /// Resume it, as the wrist's « Reprendre » does (#1049).
    case resume
}
