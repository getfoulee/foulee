import FouleeDomain
import Foundation
import Testing

@Suite("Heart-rate device")
struct WorkoutDetailHeartRateDeviceTests {
    private let start = Date(timeIntervalSince1970: 1_754_000_000)

    private func detail(_ devices: [String?]) -> WorkoutDetail {
        let summary = WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(600),
            durationSeconds: 600,
            distanceKm: 2,
            activeCalories: 120,
            sourceName: "Foulée"
        )
        let samples = devices.enumerated().map { index, device in
            HeartRateSample(id: UUID(), date: start.addingTimeInterval(Double(index) * 5), bpm: 140, device: device)
        }
        return WorkoutDetail(summary: summary, heartRateSamples: samples, stepsCount: 0)
    }

    @Test("The device with the most readings names the heart rate")
    func mostReadings() {
        let mixed = detail(["Apple Watch", "Brassard COROS", "Brassard COROS", nil])
        #expect(mixed.heartRateDevice == "Brassard COROS")
    }

    @Test("A tie goes to the device met first")
    func tie() {
        #expect(detail(["Apple Watch", "Brassard COROS"]).heartRateDevice == "Apple Watch")
    }

    @Test("Without a named device, nothing is said")
    func unnamed() {
        #expect(detail([nil, nil]).heartRateDevice == nil)
        #expect(detail([]).heartRateDevice == nil)
    }
}
