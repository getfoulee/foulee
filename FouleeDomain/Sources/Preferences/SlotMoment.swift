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

    /// Where `now` stands against the slot that starts `startMinutes` after
    /// midnight and ends at `end`; `nil` without a slot. A slot with no
    /// known end is over as soon as it has begun. The one rule of the home's
    /// top card and of « Ta journée ».
    public init?(startMinutes: Int?, end: TimeOfDay?, now: Date, calendar: Calendar = .current) {
        guard let start = startMinutes.map(TimeOfDay.init(rawMinutes:)) else { return nil }
        self.init(slot: start...max(start, end ?? start), now: TimeOfDay(date: now, calendar: calendar))
    }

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
