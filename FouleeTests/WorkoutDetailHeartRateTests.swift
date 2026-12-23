import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The heart-rate curve draws at most `maxChartPoints` readings (#1484).
@Suite("Heart-rate curve")
struct WorkoutDetailHeartRateTests {
    private func readings(_ count: Int) -> [HeartRateSample] {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        return (0..<count).map {
            HeartRateSample(id: UUID(), date: start.addingTimeInterval(Double($0) * 5), bpm: 120)
        }
    }

    @Test("Past the cap, the curve keeps at most the cap", arguments: [61, 119, 120, 2_161])
    func capped(count: Int) {
        let kept = WorkoutDetailHeartRate.downsample(readings(count))
        #expect(kept.count <= WorkoutDetailHeartRate.maxChartPoints)
        #expect(kept.count >= WorkoutDetailHeartRate.maxChartPoints / 2)
    }

    @Test("Under the cap, every reading is drawn")
    func underTheCap() {
        #expect(WorkoutDetailHeartRate.downsample(readings(60)).count == 60)
    }
}
