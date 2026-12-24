import Foundation

/// Where the hold on « Arrêter » stands (#1211, #1419): a quick tap or a
/// finger lifted early ends nothing, and a hold that fills the ring ends the
/// session once, however many completions the gesture and VoiceOver report.
///
/// A value, so the rule is tested rather than trusted to a gesture's order of
/// callbacks.
nonisolated struct StopHold: Equatable, Sendable {
    /// How long the finger stays on « Arrêter » before the session ends.
    static let duration: TimeInterval = 1
    /// How far the finger may slide during the hold, in points: the system's
    /// 10 cancels the hold of a thumb that drifts while walking.
    static let slideTolerance: CGFloat = 60

    enum Phase: Equatable, Sendable {
        case idle
        case holding(since: Date)
        /// The end was asked: nothing answers until `rearm()`.
        case ended
    }

    private(set) var phase = Phase.idle

    var isHolding: Bool {
        if case .holding = phase { return true }
        return false
    }

    /// A finger down. After the end, it starts nothing.
    mutating func press(at date: Date) {
        guard phase == .idle else { return }
        phase = .holding(since: date)
    }

    /// The finger up. `true` when it was lifted before the ring filled: the
    /// button says how to stop, and nothing ended.
    mutating func release(at date: Date) -> Bool {
        guard case .holding(let since) = phase else { return false }
        phase = .idle
        return date.timeIntervalSince(since) < Self.duration
    }

    /// The ring full, or VoiceOver's action. `true` the first time only: the
    /// caller ends the session then, and never again.
    mutating func complete() -> Bool {
        guard phase != .ended else { return false }
        phase = .ended
        return true
    }

    /// The end did not go through (a watch out of reach, or one that refused):
    /// « Arrêter » answers again.
    mutating func rearm() {
        guard phase == .ended else { return }
        phase = .idle
    }
}
