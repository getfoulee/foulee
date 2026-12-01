import Dependencies
import FouleeDomain
import Foundation
import Testing
import WorkoutKit
@testable import Foulee

/// The Bilan's challenges (#756), against a scheduler stub.
@MainActor
@Suite("Challenge store")
struct ChallengeStoreTests {
    nonisolated private final class Scheduler: @unchecked Sendable {
        var allowed = true
        var plans: [ScheduledChallenge] = []
        var asked = 0

        var client: WorkoutSchedulerClient {
            WorkoutSchedulerClient(
                isSupported: { true },
                requestAuthorization: { self.asked += 1; return self.allowed },
                schedule: { plan, components in
                    let date = Calendar.current.date(from: components) ?? .distantPast
                    self.plans.append(ScheduledChallenge(plan: plan, components: components, date: date))
                },
                scheduled: { self.plans },
                remove: { removed in self.plans.removeAll { $0.id == removed.id } }
            )
        }
    }

    private let now = Date(timeIntervalSinceReferenceDate: 820_000_000)

    private func store(_ scheduler: Scheduler) -> ChallengeStore {
        withDependencies {
            $0.workoutScheduler = scheduler.client
            $0.date = .constant(now)
        } operation: {
            ChallengeStore()
        }
    }

    @Test("A challenge is scheduled under its name, and listed to come")
    func schedules() async throws {
        let scheduler = Scheduler()
        let store = store(scheduler)
        let challenge = StreakChallenge(sport: .cycling, minutes: 20, date: now.addingTimeInterval(7_200))

        #expect(await store.schedule(challenge))

        let listed = try #require(store.upcoming.first)
        #expect(listed.title == challenge.title)
        #expect(SportID(listed.plan.workout.activity) == .cycling)
        #expect(scheduler.asked == 1)
    }

    @Test("A refusal schedules nothing and says so")
    func denied() async {
        let scheduler = Scheduler()
        scheduler.allowed = false
        let store = store(scheduler)

        #expect(await store.schedule(StreakChallenge(sport: .running, date: now.addingTimeInterval(7_200))) == false)
        #expect(store.isDenied)
        #expect(scheduler.plans.isEmpty)
    }

    @Test("A challenge in the past is never scheduled, nor asked for")
    func past() async {
        let scheduler = Scheduler()
        let store = store(scheduler)

        #expect(await store.schedule(StreakChallenge(sport: .running, date: now.addingTimeInterval(-60))) == false)
        #expect(scheduler.asked == 0)
    }

    @Test("Removing a challenge takes it off the list; past ones are not listed")
    func removeAndPast() async throws {
        let scheduler = Scheduler()
        let store = store(scheduler)
        await store.schedule(StreakChallenge(sport: .running, date: now.addingTimeInterval(7_200)))
        await store.schedule(StreakChallenge(sport: .walking, date: now.addingTimeInterval(3_600 * 26)))
        #expect(store.upcoming.count == 2)
        #expect(store.upcoming.first?.title == StreakChallenge(sport: .running, date: now).title, "soonest first")

        await store.remove(try #require(store.upcoming.first))
        #expect(store.upcoming.map(\.title) == [StreakChallenge(sport: .walking, date: now).title])
    }
}
