import FouleeDomain
import Foundation
import Testing

struct DayCompletionTests {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }

    /// 17 December 2026, 18:00 in Paris.
    private static let now = Date(timeIntervalSince1970: 1_797_526_800)

    private func workout(_ activity: RecordedActivity, startedHoursAgo hours: Double, minutes: Double = 40) -> WorkoutSummary {
        let start = Self.now.addingTimeInterval(-hours * 3_600)
        return WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(minutes * 60),
            durationSeconds: minutes * 60,
            distanceKm: 0,
            activeCalories: 0,
            sourceName: "Foulée",
            activity: activity
        )
    }

    private func completion(goalReached: Bool, _ workouts: [WorkoutSummary]) -> DayCompletion {
        DayCompletion(goalReached: goalReached, workouts: workouts, now: Self.now, calendar: Self.calendar)
    }

    @Test func goalNotReachedStaysPendingEvenAfterAnOuting() {
        #expect(completion(goalReached: false, [workout(.walking, startedHoursAgo: 2)]) == .pending)
    }

    @Test func goalReachedWithoutASessionIsOnlyTheGoal() {
        #expect(completion(goalReached: true, []) == .goalReached)
    }

    @Test func yesterdaysOutingDoesNotCountToday() {
        // 18:00 now: 21 h ago is 21:00 yesterday.
        #expect(completion(goalReached: true, [workout(.running, startedHoursAgo: 21)]) == .goalReached)
    }

    @Test func anOutingRecordedTodayIsAnOuting() {
        #expect(completion(goalReached: true, [workout(.walking, startedHoursAgo: 3)]) == .recorded(isOuting: true))
    }

    @Test func aGymSessionIsASessionNotAnOuting() {
        #expect(completion(goalReached: true, [workout(.strength, startedHoursAgo: 3)]) == .recorded(isOuting: false))
        #expect(completion(goalReached: true, [workout(.other, startedHoursAgo: 3)]) == .recorded(isOuting: false))
    }

    @Test func anyOutingTodayOutweighsASession() {
        let day = [workout(.walking, startedHoursAgo: 8), workout(.yoga, startedHoursAgo: 1)]
        #expect(completion(goalReached: true, day) == .recorded(isOuting: true))
    }

    @Test func anOutingEndingAfterMidnightCountsForTheDayItEnded() {
        // From 23:45 yesterday to 00:15 today.
        let late = workout(.walking, startedHoursAgo: 18.25, minutes: 30)
        #expect(completion(goalReached: true, [late]) == .recorded(isOuting: true))
    }

    @Test func anOutingWithALegOutdoorsIsAnOuting() {
        var outing = workout(.other, startedHoursAgo: 3)
        outing.legs = [workout(.poolSwimming, startedHoursAgo: 3), workout(.cycling, startedHoursAgo: 2.5)]
        #expect(outing.isOuting)
        outing.legs = [workout(.poolSwimming, startedHoursAgo: 3), workout(.strength, startedHoursAgo: 2.5)]
        #expect(!outing.isOuting)
        #expect(!workout(.yoga, startedHoursAgo: 3).isOuting)
        #expect(workout(.walking, startedHoursAgo: 3).isOuting)
    }
}
