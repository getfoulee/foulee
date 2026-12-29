import FouleeDomain
import Foundation

/// « Annuler » in an outing's first seconds (#916): a start tapped by mistake
/// is undone without leaving a workout in Santé.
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

/// How often the outing's clock redraws its screen.
extension ActiveSessionStore {
    /// How often the tick redraws the screen (#1479): the goal's minutes,
    /// « GPS faible » and the end of « Annuler » need no finer.
    static let redrawStep: TimeInterval = 5

    /// Whether the elapsed time moved enough, from `shown` to `elapsed`, to
    /// redraw: a new step, or the end of the window to cancel.
    static func redraws(from shown: TimeInterval, to elapsed: TimeInterval) -> Bool {
        Int(shown / redrawStep) != Int(elapsed / redrawStep) || (shown < cancelWindow) != (elapsed < cancelWindow)
    }
}
