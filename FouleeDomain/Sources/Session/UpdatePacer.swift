import Foundation

/// When figures that move all the time are worth retelling (#784): at most
/// once per `interval`, and only when something changed since the last time.
///
/// A change of phase — a pause, a resume — is told at once and counts as the
/// last time told, so the figures that follow it wait their turn.
nonisolated public struct UpdatePacer: Equatable, Sendable {
    public let interval: TimeInterval
    private(set) var lastSentAt: Date?
    private(set) var hasChanges = false

    /// `sentAt` is when the figures were last told, if they already were.
    public init(interval: TimeInterval, sentAt: Date? = nil) {
        self.interval = interval
        lastSentAt = sentAt
    }

    /// The figures moved; they are told at the next `takeDue` that falls due.
    public mutating func noteChange() {
        hasChanges = true
    }

    /// Whether the figures are to be told at `now`. `true` counts them told.
    public mutating func takeDue(at now: Date) -> Bool {
        guard hasChanges else { return false }
        if let lastSentAt, now.timeIntervalSince(lastSentAt) < interval { return false }
        markSent(at: now)
        return true
    }

    /// Everything was just told at `now`, out of turn.
    public mutating func markSent(at now: Date) {
        lastSentAt = now
        hasChanges = false
    }
}
