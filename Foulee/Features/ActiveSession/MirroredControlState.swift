import Foundation

/// What the iPhone's « Pause » and « Reprendre » know of an Apple Watch
/// outing (#1419): the watch decides, the phone only asks.
///
/// The label follows what the watch last confirmed, never the tap. While a
/// pause is asked and not yet confirmed, the button waits rather than taking
/// a second tap the other way; a request that could not reach the watch says
/// so until the watch is heard again.
nonisolated struct MirroredControlState: Equatable, Sendable {
    /// How long a request waits for the watch's answer before the button
    /// answers again: HealthKit hands the watch's figures over in batches.
    static let answerWait: Duration = .seconds(10)

    /// The pause or the resume asked and not yet confirmed: `true` for pause.
    private(set) var pendingPause: Bool?
    /// The last request never reached the watch.
    private(set) var isLinkLost = false

    var isWaiting: Bool { pendingPause != nil }

    /// « Pause » (`true`) or « Reprendre » (`false`) touched. Ignored while
    /// another request waits: `false` then, and nothing is sent.
    mutating func ask(pausing: Bool) -> Bool {
        guard pendingPause == nil else { return false }
        pendingPause = pausing
        return true
    }

    /// Whether the request left the phone. Undelivered, it waits no more.
    mutating func sent(delivered: Bool) {
        isLinkLost = !delivered
        if !delivered { pendingPause = nil }
    }

    /// « Arrêter » asked: only whether it reached the watch matters here,
    /// the end itself closes the screen.
    mutating func stopSent(delivered: Bool) {
        isLinkLost = !delivered
    }

    /// The watch's figures arrived: the link is back, and a pause it now
    /// reports is confirmed.
    mutating func heard(isPaused: Bool) {
        isLinkLost = false
        if pendingPause == isPaused { pendingPause = nil }
    }

    /// No answer in time: the button follows the watch's last word again.
    mutating func expire(pausing: Bool) {
        guard pendingPause == pausing else { return }
        pendingPause = nil
    }
}
