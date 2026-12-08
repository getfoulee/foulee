import os

/// How long a screen waits for its real data (#909): an interval in
/// Instruments' Points of Interest, and its duration in the `performance` log,
/// so a gain can be read on a device without Instruments too.
///
/// Ends once: a store that publishes on every refresh closes only the first
/// one, the wait the user actually sat through.
nonisolated public final class FluidityInterval: Sendable {
    private static let signposter = OSSignposter(subsystem: "com.eno33.foulee", category: .pointsOfInterest)

    private let name: StaticString
    private let start: ContinuousClock.Instant
    private let state: OSAllocatedUnfairLock<UncheckedSendableBox<OSSignpostIntervalState>?>

    public init(_ name: StaticString, start: ContinuousClock.Instant = .now) {
        self.name = name
        self.start = start
        let interval = Self.signposter.beginInterval(name, id: Self.signposter.makeSignpostID())
        state = OSAllocatedUnfairLock(initialState: UncheckedSendableBox(interval))
    }

    /// Closes the interval and returns how long it lasted; `nil` when it was
    /// already closed.
    @discardableResult
    public func end(at now: ContinuousClock.Instant = .now) -> Duration? {
        let interval = state.withLock { state in
            defer { state = nil }
            return state
        }
        guard let interval else { return nil }
        Self.signposter.endInterval(name, interval.value)
        let elapsed = now - start
        let milliseconds = Int(elapsed / .milliseconds(1))
        FouleeLog.performance.notice("\(String(describing: self.name), privacy: .public) : \(milliseconds, privacy: .public) ms")
        return elapsed
    }
}

/// The waits the épic « Une app fluide » measures before and after (#909).
nonisolated public enum FluidityMilestones {
    /// From the first frame of the app to the first Today drawn from Health.
    /// Begun by the root view, never by a background launch, which has no
    /// screen to wait for.
    public static let todayData = OSAllocatedUnfairLock<FluidityInterval?>(initialState: nil)

    /// Starts the launch interval, once per process.
    public static func beginTodayData() {
        todayData.withLock { interval in
            if interval == nil { interval = FluidityInterval("Today real data") }
        }
    }

    /// Ends it, if it was begun.
    public static func endTodayData() {
        todayData.withLock { $0 }?.end()
    }
}
