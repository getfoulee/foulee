import Testing
@testable import FouleeDomain

/// The sports the iPhone asks where to run, with the watch app installed (#1081).
@Suite("Counts more on the wrist")
struct CountsMoreOnWristTests {
    @Test("Strength, swims, rides and the slopes count more on the wrist",
          arguments: [SportID.strength, .poolSwimming, .openWaterSwimming, .cycling, .downhillSkiing])
    func wrist(_ sport: SportID) {
        #expect(sport.descriptor.countsMoreOnWrist)
    }

    @Test("A walk, a run or yoga start straight away", arguments: [SportID.walking, .running, .yoga])
    func phone(_ sport: SportID) {
        #expect(!sport.descriptor.countsMoreOnWrist)
    }
}
