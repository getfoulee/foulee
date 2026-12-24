import Foundation
import Testing
@testable import FouleeDomain

/// « … enregistrée »: the title an outing arrives with, sport by sport.
@Suite("Session recorded title")
struct SessionRecordedTitleTests {
    let fixtures = SessionHighlightTests()

    /// The arrival's title for every sport, in French then in English. The
    /// participle agrees with the noun, so the title never starts with the
    /// sport's label (« Vélo enregistrée »).
    static let titles: [SportID: (french: String, english: String)] = [
        .walking: ("Marche enregistrée", "Walk saved"),
        .running: ("Course enregistrée", "Run saved"),
        .hiking: ("Randonnée enregistrée", "Hike saved"),
        .trailRunning: ("Course en trail enregistrée", "Trail run saved"),
        .strength: ("Séance de renfo enregistrée", "Strength session saved"),
        .hiit: ("Séance de HIIT enregistrée", "HIIT session saved"),
        .yoga: ("Séance de yoga enregistrée", "Yoga session saved"),
        .rowing: ("Séance de rameur enregistrée", "Rowing session saved"),
        .elliptical: ("Séance d'elliptique enregistrée", "Elliptical session saved"),
        .indoorRunning: ("Course sur tapis enregistrée", "Treadmill run saved"),
        .cycling: ("Sortie à vélo enregistrée", "Ride saved"),
        .indoorCycling: ("Séance de vélo d'intérieur enregistrée", "Indoor ride saved"),
        .poolSwimming: ("Séance de natation enregistrée", "Swim saved"),
        .openWaterSwimming: ("Nage en eau libre enregistrée", "Open-water swim saved"),
        .triathlon: ("Séance de triathlon enregistrée", "Triathlon saved"),
        .downhillSkiing: ("Sortie à ski enregistrée", "Ski session saved"),
        .crossCountrySkiing: ("Sortie en ski de fond enregistrée", "Cross-country ski session saved"),
        .snowboarding: ("Sortie en snowboard enregistrée", "Snowboard session saved")
    ]

    @Test("The arrival's title agrees with the sport", arguments: SportID.allCases)
    func recordedTitle(sport: SportID) throws {
        let expected = try #require(Self.titles[sport])
        let activity = RecordedActivity(sport: sport)
        #expect(activity.recordedTitle(locale: Locale(identifier: "fr_FR")) == expected.french)
        #expect(activity.recordedTitle(locale: Locale(identifier: "en_US")) == expected.english)
        #expect(SessionHighlight.pick(for: fixtures.benchmark(fixtures.outing(activity))).title == expected.french)
    }

    @Test("An activity Foulée cannot name is a session")
    func recordedTitleWithoutSport() {
        #expect(RecordedActivity.other.recordedTitle(locale: Locale(identifier: "fr_FR")) == "Séance enregistrée")
        #expect(RecordedActivity.other.recordedTitle(locale: Locale(identifier: "en_US")) == "Session saved")
    }
}
