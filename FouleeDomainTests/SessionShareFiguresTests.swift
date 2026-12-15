import FouleeDomain
import Foundation
import Testing

@Suite("Shared session figures")
struct SessionShareFiguresTests {
    @Test("A run's picture states its distance, its pace and its calories, not its steps")
    func run() {
        let start = Date(timeIntervalSince1970: 1_754_000_000)
        let summary = WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(1_800),
            durationSeconds: 1_800,
            distanceKm: 5,
            activeCalories: 320,
            steps: 5_200,
            sourceName: "Foulée",
            activity: .running
        )
        let kinds = SessionFigures.share(of: summary).map(\.kind)
        #expect(kinds.contains(.distance))
        #expect(kinds.contains(.pace))
        #expect(kinds.contains(.calories))
        #expect(!kinds.contains(.steps))
    }
}
