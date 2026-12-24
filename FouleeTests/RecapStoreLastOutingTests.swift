import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The home's « Dernière sortie » (#913, #1556): the latest outing of the
/// month so far, or of the month before while this one has none.
@Suite("Recap store last outing")
struct RecapStoreLastOutingTests {
    private let calendar = Calendar.iso8601Monday

    private func run(month: Int, day: Int) throws -> WorkoutSummary {
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 8)))
        return WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(1_800),
            durationSeconds: 1_800,
            distanceKm: 5,
            activeCalories: 300,
            sourceName: "Foulée",
            activity: .running
        )
    }

    private func lastOuting(on now: Date, of workouts: [WorkoutSummary]) async -> WorkoutSummary? {
        await withDependencies {
            $0.date = .constant(now)
            $0.healthWorkouts.recentWorkouts = { _ in workouts }
        } operation: {
            let store = RecapStore()
            await store.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            return store.lastOuting
        }
    }

    @Test("On the 1st, the last outing is the one of the month before")
    func firstOfTheMonth() async throws {
        let first = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12)))
        let earlier = try run(month: 10, day: 12)
        let latest = try run(month: 10, day: 30)
        #expect(await lastOuting(on: first, of: [earlier, latest]) == latest)
    }

    @Test("An outing of the month so far comes before the month before")
    func monthSoFarFirst() async throws {
        let tenth = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 10, hour: 12)))
        let october = try run(month: 10, day: 30)
        let november = try run(month: 11, day: 3)
        #expect(await lastOuting(on: tenth, of: [october, november]) == november)
    }

    @Test("No outing in either month, no card")
    func none() async throws {
        let first = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12)))
        #expect(await lastOuting(on: first, of: []) == nil)
    }
}
