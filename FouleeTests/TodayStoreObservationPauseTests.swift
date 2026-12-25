import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The home stops reading Santé while nobody sees it (#1479): under an
/// outing on the phone, or in the background.
@Suite("TodayStore observation pause")
struct TodayStoreObservationPauseTests {
    private func counting(_ reads: LockedRef<Int>) -> HealthMetricsClient {
        HealthMetricsClient(
            requestAuthorization: { true },
            todayMetrics: {
                reads.set(reads.value + 1)
                return HealthMetrics(steps: 1_000, distanceKm: 0.7, activeMinutes: 10, activeCalories: 40)
            },
            dailyMinutes: { _ in [] }
        )
    }

    @Test("Back on the home, a change missed while paused is read once")
    func resumeReadsAMissedChange() async {
        let reads = LockedRef(0)
        await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics = counting(reads)
        } operation: {
            let store = TodayStore(recap: RecapStore())
            await store.setObservationPaused(true)
            #expect(store.isObservationPaused)
            store.missedHealthChange = true

            await store.setObservationPaused(false)

            #expect(reads.value == 1)
            #expect(!store.missedHealthChange)
        }
    }

    @Test("Back on the home with nothing missed, nothing is read")
    func resumeWithoutChangeReadsNothing() async {
        let reads = LockedRef(0)
        await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics = counting(reads)
        } operation: {
            let store = TodayStore(recap: RecapStore())
            await store.setObservationPaused(true)
            await store.setObservationPaused(false)

            #expect(reads.value == 0)
            #expect(!store.isObservationPaused)
        }
    }
}
