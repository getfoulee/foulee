import FouleeDomain
import Foundation

/// The ways an outing ends without « Arrêter »: the watch started a session
/// of its own, or the screen closed. Neither drops what was recorded.
extension ActiveSessionStore {
    /// What became of the phone's outing when the watch started its own.
    enum HandOver: Equatable {
        /// No outing had started: the screen closes on nothing.
        case nothingToSave
        /// Santé has the outing: the screen closes.
        case saved(SessionRecord)
        /// The outing is still held here, its save refused or under way: the
        /// end screen stays, with « Réessayer ».
        case kept
    }

    /// The watch started a session during the phone's outing: the outing is
    /// stopped and saved, whatever its length, so that Santé has it and its
    /// `HKWorkoutSession` is closed before the phone steps aside.
    func handOverToWatch() async -> HandOver {
        await stop()
        switch state {
        case .idle: return .nothingToSave
        case .finished(let recorded) where lastError == nil: return .saved(recorded)
        case .active, .paused, .stopping, .finished: return .kept
        }
    }

    /// The screen is gone. An outing still under way is stopped and saved
    /// before the store returns to idle: closing a screen drops nothing.
    func close() async {
        await stop()
        reset()
    }
}
