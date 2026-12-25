import Foundation

/// Where an instant stands against the day's time slot: what the home's
/// countdown says.
nonisolated public enum SlotMoment: Equatable, Sendable {
    /// The slot starts in so many minutes, one at least.
    case ahead(minutes: Int)
    /// From the slot's start to its end.
    case open
    /// The slot has ended: nothing left to count down to.
    case passed

    public init(slot: ClosedRange<TimeOfDay>, now: TimeOfDay) {
        if now < slot.lowerBound {
            self = .ahead(minutes: slot.lowerBound.rawMinutes - now.rawMinutes)
        } else if now <= slot.upperBound {
            self = .open
        } else {
            self = .passed
        }
    }
}
