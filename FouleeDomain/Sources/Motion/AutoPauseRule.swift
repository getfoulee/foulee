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
/// absence of movement, no fix at a riding speed for `stopDelay`, and is
/// asked about it on every tick, while a fix fast enough re-arms it. Resuming
/// takes two riding fixes in a row, so one jittery fix at a standstill does
/// not restart the clock.
///
/// Décision : (#1563) one fix every eight metres means one every `8 / speed`
/// seconds, so the delay sets the slowest ride the rule can follow.
/// - `stopDelay` is 15 s. At `stoppedSpeed` fixes are 8 s apart, and 7,2 s
///   at 4 km/h: 15 s lets a climb at 4 km/h lose one fix, or have one read
///   too slow, without pausing. It also covers a hundred metres under cover
///   at 25 km/h. A red light still pauses, 15 s after the wheels stop.
/// - Resuming asks for the same speed as riding does. Any gap between the two
///   thresholds is a range of speeds where a paused climb never resumes; the
///   two fixes in a row, each eight metres from the last, are what guards
///   against jitter.
/// - `resumeWindow` equals `stopDelay`: two fixes close enough to keep a
///   ride going are close enough to resume it.
/// A tunnel longer than `stopDelay` still pauses, since no fix at all looks
/// like a stop, and resumes on the second fix at its exit.
///
/// A manual pause suspends the rule: a pause the rider chose is never undone
/// by the bike rolling forward. The GPS is lowered for a pause by hand, and
/// takes a while to come back: a manual resume waits for its first fix, and
/// the wait for a stop starts afresh from there. Counted from the resume,
/// a GPS slower than `stopDelay` to return paused the ride on the move.
nonisolated public struct AutoPauseRule: Equatable, Sendable {
    public enum Decision: Equatable, Sendable {
        case pause
        case resume
    }

    /// Below this a fix is no proof of riding: 3,6 km/h, walking the bike.
    /// At or above it a fix keeps the ride going, and counts towards resuming.
    public static let stoppedSpeed: Double = 1.0
    /// How long without a riding fix before the ride pauses.
    public static let stopDelay: TimeInterval = 15
    /// How close the two riding fixes that resume the ride must be.
    public static let resumeWindow: TimeInterval = stopDelay

    private enum Phase: Equatable, Sendable {
        /// Riding; the last fix that proved it.
        case riding(lastMoving: Date)
        /// Resumed by the rider, no fix heard since: its silence says
        /// nothing about a stop.
        case resumed
        /// Paused by the rule; the riding fix just seen, if any.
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
        case .resumed:
            phase = .riding(lastMoving: date)
            return nil
        case .stopped(let lastFast):
            guard speed >= Self.stoppedSpeed else {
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

    /// The rider resumed by hand: riding again, the wait for a stop starting
    /// at the first fix the GPS gives back.
    public mutating func restart() {
        phase = .resumed
    }
}
