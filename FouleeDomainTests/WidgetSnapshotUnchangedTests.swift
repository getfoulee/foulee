import Foundation
import Testing
@testable import FouleeDomain

/// A refresh that measured nothing new writes and reloads nothing (#783).
@Suite("WidgetSnapshot unchanged")
struct WidgetSnapshotUnchangedTests {
    private let today = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func snapshot(steps: Int) -> WidgetSnapshot {
        WidgetSnapshot(
            steps: steps, stepsGoal: 8_000, minutes: 20, minutesGoal: 30, distanceKm: 3.2,
            calories: 180, streak: 4, waterML: 0, waterGoalML: 2_000, hydrationEnabled: false
        )
    }

    @Test("The same figures written today are unchanged")
    func same() {
        var stored = snapshot(steps: 4_200)
        stored.day = today
        #expect(snapshot(steps: 4_200).isUnchanged(from: stored, today: today))
    }

    @Test("New figures, a write from yesterday or nothing stored change it")
    func changed() {
        var stored = snapshot(steps: 4_200)
        stored.day = today
        #expect(snapshot(steps: 4_300).isUnchanged(from: stored, today: today) == false)
        #expect(snapshot(steps: 4_200).isUnchanged(from: stored, today: today.addingTimeInterval(86_400)) == false)
        #expect(snapshot(steps: 4_200).isUnchanged(from: nil, today: today) == false)
    }
}
