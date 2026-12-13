import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The same payload is not sent to the watches at every refresh (#783).
@Suite("WatchSyncBroadcast")
struct WatchSyncBroadcastTests {
    @Test("An unchanged payload waits a quarter of an hour; a change goes at once")
    func pacing() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var payload = WatchSyncPayload(streak: 911, minutesGoal: 30, stepsGoal: 8_000)
        #expect(WatchSyncBroadcast.shouldSend(payload, now: start))
        #expect(WatchSyncBroadcast.shouldSend(payload, now: start.addingTimeInterval(60)) == false)
        payload.streak = 912
        #expect(WatchSyncBroadcast.shouldSend(payload, now: start.addingTimeInterval(120)))
        #expect(WatchSyncBroadcast.shouldSend(payload, now: start.addingTimeInterval(120 + WatchSyncBroadcast.resendAfter)))
    }
}
