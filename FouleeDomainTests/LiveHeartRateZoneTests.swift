import Foundation
import Testing
@testable import FouleeDomain

/// The heart-rate zone the watch states live, on its wrist and on the
/// iPhone's mirror (#1057).
@Suite("Live heart-rate zone")
struct LiveHeartRateZoneTests {
    private let base = Date(timeIntervalSince1970: 1_754_000_000)
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")

    @Test("HealthKit's index becomes a zone number counted from the lowest")
    func number() {
        #expect(HeartRateZones.number(ofIndex: 0, among: [2, 0, 1]) == 1)
        #expect(HeartRateZones.number(ofIndex: 7, among: [5, 6, 7]) == 3)
        #expect(HeartRateZones.number(ofIndex: 4, among: [0, 1]) == nil)
    }

    @Test("The unit names the zone once there is one")
    func unit() {
        #expect(HeartRateZones.liveUnitText(zone: nil, locale: french) == "bpm")
        #expect(HeartRateZones.liveUnitText(zone: 2, locale: french) == "bpm · Z2")
        #expect(HeartRateZones.liveUnitText(zone: 4, locale: american) == "bpm · Z4")
    }

    @Test("VoiceOver adds the zone after the heart rate, never without one")
    func spoken() {
        #expect(spokenHeartRateText(142, zone: 2, locale: french) == "142 battements par minute, zone 2")
        #expect(spokenHeartRateText(142, zone: 3, locale: american) == "142 beats per minute, zone 3")
        #expect(spokenHeartRateText(142, zone: nil, locale: french) == "142 battements par minute")
        #expect(spokenHeartRateText(nil, zone: 2, locale: french) == "Fréquence cardiaque indisponible")
    }

    private func snapshot(zone: Int?) -> SessionSnapshot {
        SessionSnapshot(
            sentAt: base,
            outingStartedAt: base.addingTimeInterval(-600),
            activity: .running,
            phase: .active,
            steps: 2_480,
            distanceMeters: 1_830,
            activeCalories: 108,
            heartRate: 142,
            heartRateZone: zone
        )
    }

    @Test("The zone crosses to the iPhone, and an older build's snapshot has none")
    func wire() throws {
        let data = try JSONEncoder().encode(snapshot(zone: 3))
        #expect(try JSONDecoder().decode(SessionSnapshot.self, from: data).heartRateZone == 3)

        let older = try JSONEncoder().encode(snapshot(zone: nil))
        #expect(try JSONDecoder().decode(SessionSnapshot.self, from: older).heartRateZone == nil)
    }

    @Test("A zone out of range or of the wrong type is dropped, not the snapshot")
    func tolerant() throws {
        for value in ["42", "0", "\"deux\""] {
            let json = """
            {"sentAt": 0, "outingStartedAt": -600, "steps": 10, "heartRate": 142, "heartRateZone": \(value)}
            """
            let decoded = try JSONDecoder().decode(SessionSnapshot.self, from: Data(json.utf8))
            #expect(decoded.heartRateZone == nil)
            #expect(decoded.heartRate == 142)
        }
    }
}
