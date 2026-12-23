import Foundation

/// When the wrist sends the iPhone a snapshot of the outing (issues #278,
/// #1480): one every `interval` while a phone listens, one every
/// `unheardInterval` once a send went unheard, none while iOS refuses the
/// mirror. The moments a tick cannot carry — the start, a change of sport,
/// the end — are sent out of turn and count as the last send.
nonisolated public struct MirrorSendSchedule: Equatable, Sendable {
    /// Long enough to be free, short enough that a phone woken at any moment
    /// finds something recent. Nothing hangs on the exact figure — the phone
    /// dates what it shows.
    public static let interval: TimeInterval = 8
    /// An iPhone out of range or not mirroring is asked again now and then,
    /// not every few seconds over the whole route.
    public static let unheardInterval: TimeInterval = 60

    /// When a snapshot last went to the phone; `nil` until the first.
    public private(set) var lastSentAt: Date?
    /// iOS refused to mirror this leg: nothing is built for it.
    public var isRefused = false
    /// The last send failed: no phone is listening right now.
    public private(set) var isUnheard = false

    public init() {}

    /// Whether a periodic snapshot is due at `now`.
    public func isDue(at now: Date) -> Bool {
        guard !isRefused else { return false }
        guard let lastSentAt else { return true }
        let wait = isUnheard ? Self.unheardInterval : Self.interval
        return now.timeIntervalSince(lastSentAt) >= wait
    }

    /// A snapshot goes out at `now`, due or not.
    public mutating func sending(at now: Date) {
        lastSentAt = now
    }

    /// Whether the phone took the last snapshot.
    public mutating func heard(_ heard: Bool) {
        isUnheard = !heard
    }
}
