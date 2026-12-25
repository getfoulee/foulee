import Foundation
import Testing
@testable import FouleeDomain

/// One rounding for a pace, written and spoken, on the watch and the iPhone:
/// to the nearest second, a half going up.
@Suite("Pace rounding")
struct PaceRoundingTests {
    private let french = Locale(identifier: "fr_FR")

    @Test("A pace rounds to the nearest second, a half going up", arguments: [
        (329.4, "5'29\"/km"),
        (329.5, "5'30\"/km"),
        (329.9, "5'30\"/km"),
        (330.4, "5'30\"/km"),
        (59.4, "0'59\"/km"),
        (59.5, "1'00\"/km"),
        (359.5, "6'00\"/km")
    ])
    func rounding(secondsPerKm: TimeInterval, written: String) {
        #expect(paceText(secondsPerKm: secondsPerKm, roundedTo: 1) == written)
        // Over a stretch: the same figure as the live one.
        #expect(secondsPerKm.paceText(overKm: 1) == written)
    }

    @Test("VoiceOver says the seconds that are written", arguments: [
        (329.4, "5 minutes et 29 secondes par kilomètre"),
        (329.5, "5 minutes et 30 secondes par kilomètre"),
        (329.9, "5 minutes et 30 secondes par kilomètre"),
        (59.5, "1 minute par kilomètre"),
        (359.5, "6 minutes par kilomètre")
    ])
    func spoken(secondsPerKm: TimeInterval, said: String) {
        #expect(plain(spokenPaceText(secondsPerKm: secondsPerKm, locale: french)) == said)
    }

    @Test("A whole outing and its live pace state one figure for one stretch")
    func oneFigureEverywhere() throws {
        // 10 km in 54 min 59.6 s: 329.96 s a kilometre.
        let duration: TimeInterval = 3_299.6
        let written = try #require(duration.paceText(overKm: 10))
        #expect(written == "5'30\"/km")
        #expect(paceText(secondsPerKm: duration / 10, roundedTo: 1) == written)
        #expect(duration.spokenPaceText(overKm: 10) == spokenPaceText(secondsPerKm: 330))
        #expect(TimeInterval(329.96).paceText(overKm: 1) == written)
    }

    @Test("A swim's pace per 100 m is written and said with the same seconds")
    func per100m() {
        // 1 255 s a kilometre: 125.5 s per 100 m.
        #expect(pacePer100mText(secondsPerKm: 1_255) == "2'06\"/100\u{00A0}m")
        #expect(plain(spokenPacePer100mText(secondsPerKm: 1_255, locale: french)) == "2 minutes et 6 secondes aux 100 mètres")
        #expect(pacePer100mText(secondsPerKm: 1_254) == "2'05\"/100\u{00A0}m")
        #expect(plain(spokenPacePer100mText(secondsPerKm: 1_254, locale: french)) == "2 minutes et 5 secondes aux 100 mètres")
    }

    @Test("A coarser step rounds the same way, and nonsense is zero")
    func steps() {
        #expect(paceSeconds(327.5, roundedTo: 5) == 330)
        #expect(paceSeconds(327.4, roundedTo: 5) == 325)
        #expect(paceSeconds(.infinity) == 0)
        #expect(paceSeconds(.nan) == 0)
        #expect(paceSeconds(-3) == 0)
    }
}
