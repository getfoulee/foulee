import Foundation
import Testing
@testable import FouleeDomain

/// A challenge scheduled through WorkoutKit (#756).
@Suite("Streak challenge")
struct StreakChallengeTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
    }

    @Test("It is named by its sport and its minutes")
    func title() throws {
        let challenge = StreakChallenge(sport: .cycling, minutes: 20, date: try date(2, 18, 0))
        #expect(challenge.title == kitText("\(SportID.cycling.descriptor.label) · 20 min"))
    }

    @Test("Only a challenge in the future can be scheduled")
    func future() throws {
        let challenge = StreakChallenge(sport: .running, date: try date(2, 18, 0))
        #expect(challenge.isSchedulable(at: try date(2, 17, 59)))
        #expect(challenge.isSchedulable(at: try date(2, 18, 0)) == false)
    }

    @Test("WorkoutKit gets the day and the minute it starts")
    func components() throws {
        let challenge = StreakChallenge(sport: .running, date: try date(2, 18, 30))
        let components = challenge.dateComponents(calendar: calendar)
        #expect([components.year, components.month, components.day, components.hour, components.minute] == [2026, 12, 2, 18, 30])
    }

    @Test("Favourites first, and neither a swim nor a triathlon")
    func sports() {
        let sports = StreakChallenge.sports(favorites: [.cycling])
        #expect(sports.first == .cycling)
        #expect(sports.contains(.walking))
        #expect(!sports.contains(.poolSwimming))
        #expect(!sports.contains(.openWaterSwimming))
        #expect(!sports.contains(.triathlon))
    }

    @Test("It proposes the next whole hour at least an hour away")
    func defaultDate() throws {
        #expect(StreakChallenge.defaultDate(after: try date(2, 17, 20), calendar: calendar) == (try date(2, 19, 0)))
        #expect(StreakChallenge.defaultDate(after: try date(2, 17, 0), calendar: calendar) == (try date(2, 18, 0)))
        #expect(StreakChallenge.defaultDate(after: try date(2, 23, 30), calendar: calendar) == (try date(3, 1, 0)))
    }
}
