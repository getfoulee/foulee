import FouleeDomain
import Foundation
import Testing

@Suite("Heart-rate trace")
struct HeartRateTraceTests {
    private let start = Date(timeIntervalSince1970: 1_754_000_000)

    @Test("One reading every six seconds at most")
    func spacing() {
        var trace = HeartRateTrace()
        trace.record(120, at: start)
        trace.record(121, at: start.addingTimeInterval(2))
        trace.record(125, at: start.addingTimeInterval(6))
        #expect(trace.readings.map(\.bpm) == [120, 125])
    }

    @Test("Only the last three minutes are kept, about thirty readings")
    func window() {
        var trace = HeartRateTrace()
        for second in stride(from: 0, through: 600, by: 6) {
            trace.record(130, at: start.addingTimeInterval(Double(second)))
        }
        #expect(trace.readings.count == 31)
        #expect(trace.readings.first?.date == start.addingTimeInterval(420))
    }

    @Test("A reading is the wearer's for thirty seconds, then nothing")
    func expiry() {
        let reading = HeartRateReading(date: start, bpm: 148)
        #expect(reading.bpm(at: start) == 148)
        #expect(reading.bpm(at: start.addingTimeInterval(HeartRateReading.maximumAge)) == 148)
        #expect(reading.bpm(at: start.addingTimeInterval(HeartRateReading.maximumAge + 1)) == nil)
        // A sample dated a moment ahead of the clock is fresh.
        #expect(reading.bpm(at: start.addingTimeInterval(-2)) == 148)
    }

    @Test("A reading falls in the zone whose bounds hold it")
    func zoneOfReading() {
        let zones = [
            HeartRateZones.Zone(number: 1, lowerBPM: nil, upperBPM: 120, seconds: 0),
            HeartRateZones.Zone(number: 2, lowerBPM: 120, upperBPM: 140, seconds: 0),
            HeartRateZones.Zone(number: 3, lowerBPM: 140, upperBPM: nil, seconds: 0)
        ]
        #expect(HeartRateZones.Zone.containing(110, in: zones)?.number == 1)
        #expect(HeartRateZones.Zone.containing(120, in: zones)?.number == 2)
        #expect(HeartRateZones.Zone.containing(175, in: zones)?.number == 3)
    }
}
