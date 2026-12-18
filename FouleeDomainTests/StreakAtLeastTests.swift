import Foundation
import Testing
@testable import FouleeDomain

/// The streak on the widgets, the complications and the watch when Santé
/// shares only part of the history (#1149).
@Suite("Streak « at least » on every surface")
struct StreakAtLeastTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")

    @Test("An exact streak reads as before")
    func exact() {
        #expect(StreakText.figure(12, isAtLeast: false) == "12")
        #expect(StreakText.days(12, isAtLeast: false, locale: french) == "12 j")
        #expect(StreakText.inARow(12, isAtLeast: false, locale: french) == "12 j d'affilée")
        #expect(spokenStreakText(days: 12, isAtLeast: false, locale: french) == spokenStreakText(days: 12, locale: french))
    }

    @Test("A streak that reaches the first shared day says « at least »")
    func atLeast() {
        #expect(StreakText.figure(30, isAtLeast: true) == "30+")
        #expect(StreakText.days(30, isAtLeast: true, locale: french) == "30+ j")
        #expect(StreakText.inARow(30, isAtLeast: true, locale: french) == "30+ j d'affilée")
        #expect(spokenStreakText(days: 30, isAtLeast: true, locale: french) == "Au moins 30 jours d'affilée")
        #expect(StreakText.days(30, isAtLeast: true, locale: american) == "30+ days")
        #expect(spokenStreakText(days: 30, isAtLeast: true, locale: american) == "At least a 30-day streak")
    }

    @Test("The flag crosses to the widgets and the watch, and an older build's has none")
    func wire() throws {
        var snapshot = WidgetSnapshot.placeholder
        snapshot.streak = 30
        snapshot.streakIsAtLeast = true
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded.streakIsAtLeast)

        let payload = WatchSyncPayload(streak: 30, minutesGoal: 20, stepsGoal: 6_000, streakIsAtLeast: true)
        #expect(try JSONDecoder().decode(WatchSyncPayload.self, from: JSONEncoder().encode(payload)).streakIsAtLeast)

        let older = Data(#"{"streak": 30, "minutesGoal": 20, "stepsGoal": 6000}"#.utf8)
        #expect(try JSONDecoder().decode(WatchSyncPayload.self, from: older).streakIsAtLeast == false)
        let olderSnapshot = Data(#"""
        {"steps": 0, "stepsGoal": 6000, "minutes": 0, "minutesGoal": 20, "distanceKm": 0, "calories": 0, "streak": 30}
        """#.utf8)
        #expect(try JSONDecoder().decode(WidgetSnapshot.self, from: olderSnapshot).streakIsAtLeast == false)
    }
}
