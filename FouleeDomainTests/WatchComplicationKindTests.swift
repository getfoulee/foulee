import FouleeDomain
import Foundation
import Testing

/// Which complications a payload from the iPhone reloads.
@Suite("Watch complication kinds")
struct WatchComplicationKindTests {
    private let payload = WatchSyncPayload(
        streak: 7, minutesGoal: 30, stepsGoal: 8_000,
        hydrationEnabled: true, hydrationGoalML: 2_000, hydrationGlassML: 250
    )

    private func kinds(_ change: (inout WatchSyncPayload) -> Void) -> [String] {
        var new = payload
        change(&new)
        return WatchComplicationKind.kinds(changedFrom: payload, to: new)
    }

    @Test("A first payload reloads every complication")
    func firstPayload() {
        #expect(Set(WatchComplicationKind.kinds(changedFrom: nil, to: payload)) == [
            WatchComplicationKind.streak, WatchComplicationKind.stat,
            WatchComplicationKind.hydration, WatchComplicationKind.start
        ])
    }

    @Test("Each complication is reloaded by the fields it draws, and by no other")
    func byField() {
        #expect(kinds { $0.streak = 8 } == [WatchComplicationKind.streak])
        #expect(kinds { $0.streakIsAtLeast.toggle() } == [WatchComplicationKind.streak])
        #expect(kinds { $0.stepsGoal = 10_000 } == [WatchComplicationKind.stat])
        #expect(kinds { $0.minutesGoal = 45 } == [WatchComplicationKind.streak, WatchComplicationKind.stat])
        #expect(kinds { $0.activeDays = Weekday.workWeek } == [WatchComplicationKind.streak])
        #expect(kinds { $0.goalMetOn = Date(timeIntervalSince1970: 1_754_000_000) } == [WatchComplicationKind.streak])
        #expect(kinds { $0.hydrationGoalML = 2_500 } == [WatchComplicationKind.hydration])
        #expect(kinds { $0.lastSport = LastSport(.running, at: Date(timeIntervalSince1970: 1_754_000_000)) }
            == [WatchComplicationKind.start])
        #expect(kinds { $0.favoriteSports = [.walking, .cycling] } == [WatchComplicationKind.start])
    }

    @Test("A setting no complication draws reloads none")
    func settingsAlone() {
        #expect(kinds { $0.announcesKilometres.toggle() }.isEmpty)
        #expect(kinds { $0.pausesRidesAtStops.toggle() }.isEmpty)
        #expect(kinds { $0.hydrationGlassML = 330 }.isEmpty)
        #expect(kinds { $0.hydrationSnoozeMinutes = 30 }.isEmpty)
    }

    @Test("Several changes reload each complication once")
    func severalChanges() {
        #expect(kinds {
            $0.streak = 8
            $0.stepsGoal = 10_000
        } == [WatchComplicationKind.streak, WatchComplicationKind.stat])
    }

    /// The system finds a complication on a face by its kind.
    @Test("The kinds keep their identifiers")
    func identifiers() {
        #expect(WatchComplicationKind.streak == "com.eno33.foulee.streakComplication")
        #expect(WatchComplicationKind.stat == "com.eno33.foulee.watchStatComplication")
    }
}
