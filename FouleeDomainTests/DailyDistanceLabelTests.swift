import Foundation
import Testing
@testable import FouleeDomain

/// The day's distance is on foot only, and says so (#1025).
@Suite("Daily distance label")
struct DailyDistanceLabelTests {
    @Test("The tile says « À pied », the stats screen « Distance à pied »")
    func onFoot() {
        #expect(MetricID.distance.title == "À pied")
        #expect(MetricID.distance.fullTitle == "Distance à pied")
        #expect(MetricID.steps.fullTitle == MetricID.steps.title)
    }

    @Test("A ride's own distance is still a « Distance »")
    func workoutDistance() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let ride = WorkoutSummary(
            id: UUID(), startedAt: start, endedAt: start.addingTimeInterval(3_600), durationSeconds: 3_600,
            distanceKm: 30, activeCalories: 0, sourceName: "Foulée", activity: RecordedActivity(sport: .cycling)
        )
        let distance = SessionFigures.figures(of: ride, locale: Locale(identifier: "fr_FR")).first { $0.kind == .distance }
        #expect(distance?.title == "Distance")
    }
}
