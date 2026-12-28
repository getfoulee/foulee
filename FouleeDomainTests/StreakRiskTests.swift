import Foundation
import Testing
@testable import FouleeDomain

/// The streak in danger on the evening of an active day (#758).
@Suite("Streak in danger")
struct StreakRiskTests {
    private let calendar = Calendar.iso8601Monday

    /// 28 December 2026, a Monday.
    private func monday(_ hour: Int, _ minute: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: hour, minute: minute)))
    }

    private func start(
        streak: Int = 12,
        isGoalMet: Bool = false,
        activeDays: Set<Weekday>? = Weekday.workWeek,
        now: Date
    ) -> Date? {
        StreakRisk.start(streak: streak, isGoalMet: isGoalMet, activeDays: activeDays, now: now, calendar: calendar)
    }

    @Test("From 18:00 on an active day whose goal is not met")
    func evening() throws {
        #expect(try start(now: monday(9)) == monday(18))
        #expect(try start(now: monday(21)) == monday(18))
        // No day chosen means every day.
        #expect(try start(activeDays: [], now: monday(9)) == monday(18))
    }

    @Test("Never without a streak, with the goal met, on a rest day, or on days nobody sent")
    func notInDanger() throws {
        let now = try monday(20)
        #expect(start(streak: 0, now: now) == nil)
        #expect(start(isGoalMet: true, now: now) == nil)
        #expect(start(activeDays: [.tuesday], now: now) == nil)
        #expect(start(activeDays: nil, now: now) == nil)
    }

    @Test("The evening is drawn ahead, and over at midnight")
    func entriesAhead() throws {
        let entry = StreakEntry(date: try monday(9), streak: 12, activityMode: .running, isAtLeast: true)
        let entries = entry.entries(inDangerFrom: try monday(18), calendar: calendar)
        #expect(try entries.map(\.date) == [monday(9), monday(18), monday(24)])
        #expect(entries.map(\.isAtRisk) == [false, true, false])
        #expect(entries.allSatisfy { $0.streak == 12 && $0.activityMode == .running && $0.isAtLeast && $0.isKnown })
        #expect(entries.map(\.relevanceScore) == [0.2, 1, 0.2])
    }

    @Test("In the evening the danger is said at once")
    func entriesInTheEvening() throws {
        let entry = StreakEntry(date: try monday(19, 30), streak: 12)
        let entries = entry.entries(inDangerFrom: try monday(18), calendar: calendar)
        #expect(try entries.map(\.date) == [monday(19, 30), monday(24)])
        #expect(entries.map(\.isAtRisk) == [true, false])
        #expect(entry.entries(inDangerFrom: nil, calendar: calendar).map(\.isAtRisk) == [false])
    }

    @Test("The active days and the goal's day cross to the widgets and the watch, and an older build sends none")
    func crossing() throws {
        let day = try monday(0)
        let payload = WatchSyncPayload(streak: 3, minutesGoal: 20, stepsGoal: 6_000, activeDays: [.monday, .friday], goalMetOn: day)
        let sent = try JSONDecoder().decode(WatchSyncPayload.self, from: JSONEncoder().encode(payload))
        #expect(sent == payload)
        let old = try JSONDecoder().decode(WatchSyncPayload.self, from: Data(#"{"streak":3,"minutesGoal":20,"stepsGoal":6000}"#.utf8))
        #expect(old.activeDays == nil)
        #expect(old.goalMetOn == nil)

        var snapshot = WidgetSnapshot.placeholder
        snapshot.activeDays = [.monday, .friday]
        let read = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(read.activeDays == [.monday, .friday])
    }
}
