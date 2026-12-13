import FouleeDomain
import Foundation
import os

/// The phone-computed state every watch shows: the streak, the goals, the
/// activity mode and the hydration settings. The Apple Watch gets it over
/// WatchConnectivity, a Garmin watch over Connect IQ (ADR 0009, D5). One entry
/// point, so the two watches can never be told different things.
nonisolated enum WatchSyncBroadcast {
    /// How long a payload already sent is not sent again (#783). Past it,
    /// the same payload goes again: a Garmin watch that was out of reach
    /// hears it then.
    static let resendAfter: TimeInterval = 15 * 60

    private static let lastSent = OSAllocatedUnfairLock<(payload: WatchSyncPayload, at: Date)?>(initialState: nil)

    static func send(_ payload: WatchSyncPayload, now: Date = Date()) {
        guard shouldSend(payload, now: now) else { return }
        PhoneWatchSync.shared.send(payload)
        GarminConnectIQBridge.shared.sendSync(payload)
    }

    /// Whether `payload` differs from the last one sent, or that one is
    /// older than `resendAfter`; notes it as sent when so.
    static func shouldSend(_ payload: WatchSyncPayload, now: Date) -> Bool {
        lastSent.withLock { last in
            if let last, last.payload == payload, now.timeIntervalSince(last.at) < resendAfter { return false }
            last = (payload, now)
            return true
        }
    }
}
