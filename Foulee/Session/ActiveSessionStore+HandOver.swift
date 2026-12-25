import FouleeDomain
import Foundation

/// An outing ended without « Arrêter »: the watch started a session of its
/// own. What was recorded is not dropped.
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
        // `stop()` leaves at once when « Arrêter » came first: Santé may
        // still be writing, and can refuse yet.
        case .finished(let recorded) where lastError == nil && !isSaving: return .saved(recorded)
        case .active, .paused, .stopping, .finished: return .kept
        }
    }
}
