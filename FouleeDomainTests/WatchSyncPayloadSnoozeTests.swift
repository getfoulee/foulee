import Foundation
import Testing
@testable import FouleeDomain

/// The hydration reminder's snooze, the same on the wrist as on the iPhone
/// (#1068).
@Suite("Watch sync payload snooze")
struct WatchSyncPayloadSnoozeTests {
    @Test("The snooze delay round-trips")
    func roundTrips() throws {
        let sent = WatchSyncPayload(streak: 3, minutesGoal: 20, stepsGoal: 6_000, hydrationSnoozeMinutes: 30)
        let read = try JSONDecoder().decode(WatchSyncPayload.self, from: JSONEncoder().encode(sent))
        #expect(read.hydrationSnoozeMinutes == 30)
    }

    @Test("A payload from an iPhone older than #1068 snoozes 15 minutes")
    func olderIPhone() throws {
        let old = Data(#"{"streak":3,"minutesGoal":20,"stepsGoal":6000}"#.utf8)
        #expect(try JSONDecoder().decode(WatchSyncPayload.self, from: old).hydrationSnoozeMinutes == 15)
    }

    @Test("A delay out of range reads as 15 minutes rather than a trigger that cannot fire")
    func outOfRange() throws {
        let zero = Data(#"{"streak":3,"minutesGoal":20,"stepsGoal":6000,"hydrationSnoozeMinutes":0}"#.utf8)
        #expect(try JSONDecoder().decode(WatchSyncPayload.self, from: zero).hydrationSnoozeMinutes == 15)
    }

    @Test("Both devices title the snooze with its delay")
    func titleNamesTheDelay() {
        #expect(HydrationNotification.snoozeActionTitle(minutes: 30).contains("30"))
    }
}
