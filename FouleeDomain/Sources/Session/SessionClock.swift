import Foundation

/// The time a session has run, pauses left out: the iPhone's outing and each
/// leg of the watch's count it the same way.
///
/// Three values say it all: when the count began, how long it stood paused
/// and since resumed, and when the pause under way began. The elapsed time
/// is read at an instant, never stored, so a clock read during a pause
/// stands still.
nonisolated public struct SessionClock: Equatable, Sendable {
    /// When the count began.
    public private(set) var startedAt: Date
    /// Time spent paused and since resumed.
    public private(set) var pausedDuration: TimeInterval
    /// When the pause under way began; `nil` while the clock runs.
    public private(set) var pausedSince: Date?

    public init(startedAt: Date, pausedDuration: TimeInterval = 0, pausedSince: Date? = nil) {
        self.startedAt = startedAt
        self.pausedDuration = pausedDuration
        self.pausedSince = pausedSince
    }

    /// The clock of a session picked up at `now`, begun at `startedAt` and
    /// known to have run `elapsed`: the rest of the time since was paused.
    public init(startedAt: Date, elapsed: TimeInterval, at now: Date, isPaused: Bool) {
        self.init(
            startedAt: startedAt,
            pausedDuration: max(0, now.timeIntervalSince(startedAt) - elapsed),
            pausedSince: isPaused ? now : nil
        )
    }

    /// The clock of a session picked up at `now` of which only the time run
    /// is known: it reads `elapsed` at `now`.
    public init(elapsed: TimeInterval, at now: Date, isPaused: Bool) {
        self.init(startedAt: now.addingTimeInterval(-elapsed), pausedSince: isPaused ? now : nil)
    }

    public var isPaused: Bool { pausedSince != nil }

    /// The time run up to `instant`: the time already paused is left out,
    /// and the pause under way up to `instant`.
    public func elapsed(at instant: Date) -> TimeInterval {
        let pausing = pausedSince.map { max(0, instant.timeIntervalSince($0)) } ?? 0
        return max(0, instant.timeIntervalSince(startedAt) - pausedDuration - pausing)
    }

    /// The instant the clock would have read zero, for a screen that runs it
    /// on its own; `nil` while paused, when the clock stands still.
    public var basis: Date? {
        isPaused ? nil : startedAt.addingTimeInterval(pausedDuration)
    }

    /// Stops the clock at `now`. A clock already paused keeps its pause.
    public mutating func pause(at now: Date) {
        guard pausedSince == nil else { return }
        pausedSince = now
    }

    /// Runs the clock again from `now`. No-op when it is not paused.
    public mutating func resume(at now: Date) {
        guard let since = pausedSince else { return }
        pausedDuration += max(0, now.timeIntervalSince(since))
        pausedSince = nil
    }

    /// The clock of the stretch that takes over at `boundary`, when this one
    /// had paused `pausedBefore` by the time the handover began.
    ///
    /// What was paused before stays with the stretch that ends. A pause that
    /// landed during the handover goes to the next one: still under way, it
    /// stands from the pause, or from `boundary` if that came later; already
    /// ended, it is time the next stretch leaves out.
    public func handedOver(at boundary: Date, pausedBefore: TimeInterval) -> SessionClock {
        SessionClock(
            startedAt: boundary,
            pausedDuration: max(0, pausedDuration - pausedBefore),
            pausedSince: pausedSince.map { max($0, boundary) }
        )
    }
}
