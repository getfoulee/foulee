import FouleeDomain
import Testing

/// What the iPhone's live block leads with, for every sport the iPhone
/// records (#1230).
struct LiveBlockLeadTests {
    private static let expected: [SessionActivity: LiveBlockLead] = [
        .walking: .pace, .running: .pace, .indoorRunning: .pace,
        .hiking: .climb, .trailRunning: .climb,
        .cycling: .speed,
        .strength: .calories, .hiit: .calories, .yoga: .calories, .rowing: .calories, .elliptical: .calories
    ]

    @Test(arguments: SportChoice.recordable(on: .phone))
    func leadOfEveryPhoneSport(activity: SessionActivity) {
        let descriptor = activity.sport.descriptor
        if let lead = Self.expected[activity] {
            #expect(descriptor.liveBlockLead == lead)
        }
        // No gym session ever leads with a pace over « 0 km ».
        if !descriptor.measuresDistance {
            #expect(descriptor.liveBlockLead == .calories || descriptor.liveBlockLead == .speed)
        }
    }

    @Test func everyExpectedSportIsRecordedOnThePhone() {
        let phone = Set(SportChoice.recordable(on: .phone))
        for activity in Self.expected.keys where !phone.contains(activity) {
            Issue.record("\(activity) is not recorded on the phone")
        }
    }
}
