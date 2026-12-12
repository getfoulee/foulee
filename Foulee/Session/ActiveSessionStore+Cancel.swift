import FouleeDomain
import Foundation

/// « Annuler » in an outing's first seconds (#916): a sport picked in
/// « Quel sport ? » starts at once, as on the watch, so a wrong pick must be
/// undone without leaving a workout in Santé.
extension ActiveSessionStore {
    /// How long « Annuler » stays on the session screen (#916): long enough to
    /// undo a sport picked by mistake, short enough not to lose a real outing.
    static let cancelWindow: TimeInterval = 10

    /// Whether `session` is still young enough to be cancelled.
    static func canCancel(_ session: SessionRecord) -> Bool {
        session.elapsed < cancelWindow
    }

    /// Drop the outing just started by mistake (#916): nothing is saved in
    /// Santé, the Live Activity ends and the watch is told, as after `stop()`
    /// but without the end screen.
    func cancel() async {
        switch state {
        case .active, .paused: break
        case .idle, .stopping, .finished: return
        }
        let opening = sessionOpening
        reset()
        await opening?.value
        await workoutSession.discard()
    }
}
