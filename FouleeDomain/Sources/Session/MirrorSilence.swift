import Foundation

/// When the iPhone stops believing an outing mirrored from the wrist
/// (#1590), the bound ADR 0029 D5 sets in the other direction.
///
/// The wrist sends a snapshot every few seconds, but HealthKit hands them
/// over in batches, minutes apart: ten minutes without one is a watch off or
/// out of reach. A pause is told once, when it starts, so its silence gets
/// longer, as on the watch. The delay runs from the last word received, on
/// the iPhone's clock.
nonisolated public enum MirrorSilence {
    /// A running outing: also when its Live Activity says it is stale.
    public static let bound: TimeInterval = 10 * 60
    /// A paused outing.
    public static let pausedBound: TimeInterval = 15 * 60

    /// How long the wrist may still say nothing at `now` before the outing
    /// is taken for gone: zero or less once it is.
    public static func remaining(heardAt: Date, isPaused: Bool, now: Date) -> TimeInterval {
        (isPaused ? pausedBound : bound) - now.timeIntervalSince(heardAt)
    }

    /// Whether the wrist has been silent for too long at `now`.
    public static func isSilent(heardAt: Date, isPaused: Bool, now: Date) -> Bool {
        remaining(heardAt: heardAt, isPaused: isPaused, now: now) <= 0
    }
}
