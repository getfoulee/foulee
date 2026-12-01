import Foundation

/// When a ride pauses at a stop and resumes when the wheels turn (#843).
///
/// Read from the GPS speed, not from CoreMotion's `cycling` and `stationary`
/// flags: CoreMotion takes about thirty seconds to change its mind, which is
/// the whole of a red light. A fix carries its own speed within a second or
/// two of the wheels stopping.
///
/// Fixes alone cannot say « stopped »: the route keeps one every eight metres,
/// so a rider at rest gets none at all. The rule therefore pauses on the
/// **absence** of movement — no fix at a riding speed for `stopDelay` — and is
/// asked about it on every tick, while a fix fast enough re-arms it. Resuming
/// takes two fast fixes in a row, so one jittery fix at a standstill does not
/// restart the clock.
///
/// A manual pause suspends the rule: a pause the rider chose is never undone
/// by the bike rolling forward, and a manual resume starts the wait afresh.
nonisolated public struct AutoPauseRule: Equatable, Sendable {
    public enum Decision: Equatable, Sendable {
        case pause
        case resume
    }

    /// Below this a fix is no proof of riding: 3,6 km/h, walking the bike.
    public static let stoppedSpeed: Double = 1.0
    /// How long without a riding fix before the ride pauses.
    public static let stopDelay: TimeInterval = 5
    /// At or above this a fix counts towards resuming: 7,2 km/h.
    public static let movingSpeed: Double = 2.0
    /// How close the two fast fixes that resume the ride must be.
    public static let resumeWindow: TimeInterval = 10

    private enum Phase: Equatable, Sendable {
        /// Riding; the last fix that proved it.
        case riding(lastMoving: Date)
        /// Paused by the rule; the fast fix just seen, if any.
        case stopped(lastFast: Date?)
        /// Paused by the rider: the rule says nothing until `restart`.
        case suspended
    }

    private var phase: Phase

    /// A ride starting at `date` counts as moving from then: no pause before
    /// the rider has had `stopDelay` to set off.
    public init(startedAt date: Date) {
        phase = .riding(lastMoving: date)
    }

    /// Hear one fix's speed, in metres a second. A negative speed is
    /// CoreLocation's « unknown » and says nothing.
    public mutating func record(speed: Double, at date: Date) -> Decision? {
        guard speed >= 0 else { return nil }
        switch phase {
        case .riding:
            if speed >= Self.stoppedSpeed {
                phase = .riding(lastMoving: date)
                return nil
            }
            return check(at: date)
        case .stopped(let lastFast):
            guard speed >= Self.movingSpeed else {
                phase = .stopped(lastFast: nil)
                return nil
            }
            guard let lastFast, date.timeIntervalSince(lastFast) <= Self.resumeWindow else {
                phase = .stopped(lastFast: date)
                return nil
            }
            phase = .riding(lastMoving: date)
            return .resume
        case .suspended:
            return nil
        }
    }

    /// Whether the ride has stood still long enough to pause, as of `now`.
    public mutating func check(at now: Date) -> Decision? {
        guard case .riding(let lastMoving) = phase,
              now.timeIntervalSince(lastMoving) >= Self.stopDelay
        else { return nil }
        phase = .stopped(lastFast: nil)
        return .pause
    }

    /// The rider paused by hand.
    public mutating func suspend() {
        phase = .suspended
    }

    /// The rider resumed by hand at `date`: riding again, with a fresh wait.
    public mutating func restart(at date: Date) {
        phase = .riding(lastMoving: date)
    }
}
