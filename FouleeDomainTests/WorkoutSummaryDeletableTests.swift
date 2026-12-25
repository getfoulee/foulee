import Foundation
import Testing
@testable import FouleeDomain

/// Only a session Foulée wrote can be deleted from Foulée (#1048).
@Suite("WorkoutSummary deletable")
struct WorkoutSummaryDeletableTests {
    private func workout(fromFoulee: Bool) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(), startedAt: .distantPast, endedAt: .distantPast, durationSeconds: 600,
            distanceKm: 1, activeCalories: 50, sourceName: "x", origin: fromFoulee ? .foulee : .otherSource
        )
    }

    @Test("A Foulée session is deletable; another app's is not")
    func single() {
        #expect(workout(fromFoulee: true).isDeletable)
        #expect(workout(fromFoulee: false).isDeletable == false)
    }

    @Test("An outing is deletable when all its legs are Foulée's, and deletes each")
    func outing() {
        var outing = workout(fromFoulee: true)
        let legs = [workout(fromFoulee: true), workout(fromFoulee: true)]
        outing.legs = legs
        #expect(outing.isDeletable)
        #expect(outing.workoutIDs == legs.map(\.id))
        outing.legs.append(workout(fromFoulee: false))
        #expect(outing.isDeletable == false)
    }
}
