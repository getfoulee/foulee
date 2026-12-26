import Foundation

/// When figures that move all the time are worth retelling (#784): at most
/// once per `interval`, and only when something changed since the last time.
///
/// With a `keepAlive`, figures that do not move are retold all the same once
/// that long has passed since they were last told: what shows them marks
/// them stale after a while, and an outing standing still is not over.
///
/// A change of phase — a pause, a resume — is told at once and counts as the
/// last time told, so the figures that follow it wait their turn.
nonisolated public struct UpdatePacer: Equatable, Sendable {
    public let interval: TimeInterval
    /// How long unchanged figures go untold; `nil` leaves them untold.
    public let keepAlive: TimeInterval?
    private(set) var lastSentAt: Date?
    private(set) var hasChanges = false

    /// `sentAt` is when the figures were last told, if they already were.
    public init(interval: TimeInterval, keepAlive: TimeInterval? = nil, sentAt: Date? = nil) {
        self.interval = interval
        self.keepAlive = keepAlive
        lastSentAt = sentAt
    }

    /// The figures moved; they are told at the next `takeDue` that falls due.
    public mutating func noteChange() {
        hasChanges = true
    }

    /// Whether the figures are to be told at `now`. `true` counts them told.
    public mutating func takeDue(at now: Date) -> Bool {
        if hasChanges {
            if let lastSentAt, now.timeIntervalSince(lastSentAt) < interval { return false }
        } else {
            // Nothing moved: what was told once is told again after `keepAlive`.
            guard let keepAlive, let lastSentAt, now.timeIntervalSince(lastSentAt) >= keepAlive else { return false }
        }
        markSent(at: now)
        return true
    }

    /// Everything was just told at `now`, out of turn.
    public mutating func markSent(at now: Date) {
        lastSentAt = now
        hasChanges = false
    }
}
