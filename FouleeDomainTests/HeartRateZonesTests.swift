import Foundation
import Testing
@testable import FouleeDomain

/// The time in each heart-rate zone of a session's detail (#1056).
@Suite("Heart-rate zones")
struct HeartRateZonesTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")

    private func zones() throws -> HeartRateZones {
        try #require(HeartRateZones(zones: [
            .init(number: 2, lowerBPM: 120, upperBPM: 140, seconds: 600),
            .init(number: 1, lowerBPM: nil, upperBPM: 120, seconds: 300),
            .init(number: 3, lowerBPM: 140, upperBPM: nil, seconds: 300),
        ]))
    }

    @Test("Zones come lowest first, each with its share of the time")
    func order() throws {
        let zones = try zones()

        #expect(zones.zones.map(\.number) == [1, 2, 3])
        #expect(zones.totalSeconds == 1_200)
        #expect(zones.share(of: zones.zones[1]) == 0.5)
    }

    @Test("No time in any zone draws nothing")
    func empty() {
        #expect(HeartRateZones(zones: [.init(number: 1, lowerBPM: nil, upperBPM: 120, seconds: 0)]) == nil)
    }

    @Test("Each range reads with its open ends")
    func ranges() throws {
        let zones = try zones().zones

        #expect(zones[0].rangeText(locale: french) == "< 120 bpm")
        #expect(zones[1].rangeText(locale: french) == "120-140 bpm")
        #expect(zones[2].rangeText(locale: american) == "> 140 bpm")
    }

    @Test("VoiceOver hears beats per minute and the time in words")
    func spoken() throws {
        let zone = try zones().zones[1]

        #expect(plain(zone.spokenText(locale: french)) == "Zone 2, de 120 à 140 battements par minute, 10 minutes")
        #expect(plain(zone.spokenText(locale: american)) == "Zone 2, 120 to 140 beats per minute, 10 minutes")
    }
}
