import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// Which kilometres the watch announces (#1020).
@Suite("Announced kilometres")
struct AnnouncedKilometreTests {
    @Test("Only kilometres run on foot are announced (#1020)")
    func onlyPacedKilometresAreAnnounced() {
        var metrics = WatchWorkoutMetrics(elapsed: 850, steps: 0, distanceMeters: 3_000, activeCalories: 0)
        metrics.splits = [
            KilometreSplit(kilometre: 1, duration: 120, activities: [.cycling]),
            KilometreSplit(kilometre: 2, duration: 330, activities: [.walking, .running]),
            KilometreSplit(kilometre: 3, duration: 400, activities: [.openWaterSwimming])
        ]
        #expect(metrics.announcedSplits.map(\.kilometre) == [2])
    }
}
