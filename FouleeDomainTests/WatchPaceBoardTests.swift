import FouleeDomain
import Foundation
import Testing

@Suite("Watch pace board")
struct WatchPaceBoardTests {
    private let now = Date(timeIntervalSince1970: 1_754_000_000)
    private let french = Locale(identifier: "fr_FR")

    /// A 24:18 outing, 12:40 of it running, the clock running.
    private func running() -> WatchWorkoutMetrics {
        var metrics = WatchWorkoutMetrics(elapsed: 24 * 60 + 18, steps: 3_900, distanceMeters: 2_410, activeCalories: 186)
        metrics.activity = .running
        metrics.timerBasis = now.addingTimeInterval(-metrics.elapsed)
        metrics.activityTotals = WatchActivityTotals(elapsed: 12 * 60 + 40, distanceMeters: 1_840)
        metrics.recentPaceSecondsPerKm = 5 * 60 + 32
        return metrics
    }

    @Test("Walking and running take the board; a ride does not")
    func layout() {
        #expect(running().showsPaceBoard)
        var ride = running()
        ride.activity = .cycling
        #expect(!ride.showsPaceBoard)
    }

    @Test("The sport's clock counts its legs over the whole outing and runs on its own")
    func sportClock() {
        let metrics = running()
        #expect(metrics.activityElapsed(at: now) == 12 * 60 + 40)
        #expect(metrics.activityElapsed(at: now.addingTimeInterval(20)) == 12 * 60 + 60)
    }

    @Test("Paused, the sport's clock stands still")
    func pausedClock() {
        var metrics = running()
        metrics.timerBasis = nil
        #expect(metrics.activityElapsed(at: now.addingTimeInterval(300)) == 12 * 60 + 40)
    }

    @Test("VoiceOver hears the sport, its time, its pace and its kilometres")
    func spoken() {
        let said = running().paceBoardSpokenText(at: now, locale: french)
        #expect(said.hasPrefix(SessionActivity.running.label))
        #expect(said.contains("allure 5 minutes"))
        #expect(said.hasSuffix(MetricID.distance.spokenText(1.84, locale: french)))
    }
}
