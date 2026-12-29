import FouleeDomain
import Foundation
import Testing

/// The app and the watch a session comes from (#1221), said once each.
@Suite("Workout recorded by")
struct WorkoutRecordedByTests {
    @Test("The app, then its watch, neither said twice", arguments: [
        ("Polar Flow", "Vantage V3", "Polar Flow · Vantage V3"),
        ("COROS", "COROS PACE 3", "COROS PACE 3"),
        ("Apple Watch de Léa", "Apple Watch", "Apple Watch de Léa"),
        ("Strava", nil, "Strava"),
        ("Strava", "", "Strava"),
        ("", "Suunto Race", "Suunto Race")
    ])
    func names(source: String, device: String?, text: String) {
        #expect(summary(source, device).recordedByText == text)
    }

    @Test("Foulée's own say Foulée alone")
    func ownSession() {
        #expect(summary("Foulée", "Apple Watch", origin: .foulee).recordedByText == "Foulée")
    }

    private func summary(_ source: String, _ device: String?, origin: WorkoutSummary.Origin = .otherSource) -> WorkoutSummary {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        return WorkoutSummary(
            id: UUID(), startedAt: start, endedAt: start.addingTimeInterval(600), durationSeconds: 600, distanceKm: 1,
            activeCalories: 50, sourceName: source, deviceName: device, origin: origin
        )
    }
}
