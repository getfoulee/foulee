import Foundation
import Testing
@testable import FouleeDomain

/// The window and the weather « Ta journée » reads from the app group (#1216).
@Suite("WidgetSnapshot — Ta journée")
struct WidgetSnapshotDayTests {
    @Test("A snapshot written before them has no window and no weather")
    func olderSnapshot() throws {
        let json = """
        {"steps":1200,"stepsGoal":6000,"minutes":8,"minutesGoal":20,\
        "distanceKm":0.9,"calories":55,"streak":3}
        """
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        #expect(decoded.walkWindowMinutes == nil)
        #expect(decoded.weatherText == nil)
        #expect(decoded.weatherSky == nil)
        #expect(decoded.walkWindowEndMinutes == nil)
        #expect(decoded.slotMoment(at: referenceNoon) == nil)
        #expect(decoded.startActivity == nil)
    }

    @Test("The window and the weather survive the round trip, the window on the day asked")
    func roundTrip() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let snapshot = WidgetSnapshot(
            steps: 0, stepsGoal: 6_000, minutes: 12, minutesGoal: 30, distanceKm: 0, calories: 0, streak: 4,
            walkWindowMinutes: 12 * 60 + 30, weatherText: "8° · Pluie", weatherSky: .rain, startActivity: .hiking,
            walkWindowEndMinutes: 13 * 60 + 30
        )
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded == snapshot)
        let morning = Date(timeIntervalSince1970: 1_716_854_400 + 9 * 3_600)
        #expect(decoded.slotMoment(at: morning, calendar: calendar) == .ahead(minutes: 210))
    }

    @Test("« Ta journée » counts down to the slot, says it is time during it, and nothing after its end (#1725)")
    func quietAfterTheSlot() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let midnight = Date(timeIntervalSince1970: 1_716_854_400)
        func moment(_ snapshot: WidgetSnapshot, _ hour: Int, _ minute: Int) -> SlotMoment? {
            snapshot.slotMoment(at: midnight.addingTimeInterval(TimeInterval(hour * 3_600 + minute * 60)), calendar: calendar)
        }
        var snapshot = WidgetSnapshot(
            steps: 0, stepsGoal: 6_000, minutes: 12, minutesGoal: 30, distanceKm: 0, calories: 0, streak: 4,
            walkWindowMinutes: 12 * 60 + 30, walkWindowEndMinutes: 13 * 60 + 30
        )
        #expect(moment(snapshot, 12, 5) == .ahead(minutes: 25))
        #expect(moment(snapshot, 12, 30) == .open)
        #expect(moment(snapshot, 13, 30) == .open)
        #expect(moment(snapshot, 13, 31) == .passed)
        #expect(moment(snapshot, 20, 0) == .passed)

        // From a build that wrote no end: over once it has begun.
        snapshot.walkWindowEndMinutes = nil
        #expect(moment(snapshot, 12, 5) == .ahead(minutes: 25))
        #expect(moment(snapshot, 12, 31) == .passed)
    }

    @Test("A sky this build does not know drops the symbol, not the snapshot")
    func unknownSky() throws {
        let json = """
        {"steps":1200,"stepsGoal":6000,"minutes":8,"minutesGoal":20,\
        "distanceKm":0.9,"calories":55,"streak":3,"weatherText":"8° · Grêle","weatherSky":"hail"}
        """
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        #expect(decoded.weatherText == "8° · Grêle")
        #expect(decoded.weatherSky == nil)
    }
}
