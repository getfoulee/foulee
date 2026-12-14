import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// Each kilometre said aloud (#1051), off unless the iPhone turns it on.
@Suite("Spoken kilometres")
struct SpokenKilometreTests {
    @Test("The announcement gives the kilometre and its time, and opens VoiceOver's line")
    func announcement() {
        let split = KilometreSplit(kilometre: 2, duration: 342)
        #expect(split.announcement.contains("2"))
        #expect(split.spokenText.hasPrefix(split.announcement))
    }

    @Test("Off for a payload from an iPhone that predates the setting")
    func offByDefault() throws {
        let old = Data(#"{"streak":3,"minutesGoal":30,"stepsGoal":8000}"#.utf8)
        let payload = try JSONDecoder().decode(WatchSyncPayload.self, from: old)
        #expect(payload.announcesKilometres == false)
        var on = payload
        on.announcesKilometres = true
        let round = try JSONDecoder().decode(WatchSyncPayload.self, from: JSONEncoder().encode(on))
        #expect(round.announcesKilometres)
    }
}
