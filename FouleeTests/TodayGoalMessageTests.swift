import FouleeDomain
import Foundation
@testable import Foulee
import Testing

/// What the home's goal card says above its tracks (#1413), in each state of
/// the day.
@MainActor
struct TodayGoalMessageTests {
    private func snapshot(steps: Int = 0, minutes: Int, walked: Bool = false, restDay: Bool = false) -> TodaySnapshot {
        TodaySnapshot(
            date: Date(timeIntervalSince1970: 0),
            steps: steps,
            stepsGoal: 8_000,
            minutes: minutes,
            minutesGoal: 30,
            distanceKm: 0,
            calories: 0,
            streak: 0,
            bestStreak: 0,
            weather: WeatherSnapshot(temperatureCelsius: 0, condition: "", advice: ""),
            weekMinutes: [],
            walkWindowStart: nil,
            hasWalkedToday: walked,
            isRestDay: restDay
        )
    }

    @Test("Minutes left until the goal, never below zero")
    func minutesLeft() {
        #expect(TodayGoalMessage(snapshot(minutes: 18), completion: .pending) == .minutesLeft(12))
        #expect(TodayGoalMessage(snapshot(minutes: 45), completion: .pending) == .minutesLeft(0))
    }

    @Test("The steps met alone still leave the minutes to do")
    func stepsMetMinutesLeft() {
        #expect(TodayGoalMessage(snapshot(steps: 8_250, minutes: 18), completion: .pending) == .minutesLeft(12))
    }

    @Test("A rest day says whether the day moved anyway")
    func restDay() {
        #expect(TodayGoalMessage(snapshot(minutes: 0, restDay: true), completion: .pending) == .restDay(moved: false))
        #expect(TodayGoalMessage(snapshot(minutes: 10, restDay: true), completion: .pending) == .restDay(moved: true))
    }

    @Test("The goal reached keeps whether a session was recorded, over a rest day")
    func reached() {
        #expect(
            TodayGoalMessage(snapshot(minutes: 32, walked: true), completion: .goalReached)
                == .reached(.goalReached, minutes: 32)
        )
        #expect(
            TodayGoalMessage(snapshot(minutes: 40, walked: true, restDay: true), completion: .recorded(isOuting: true))
                == .reached(.recorded(isOuting: true), minutes: 40)
        )
    }

    @Test("The minutes' track is full once the day counts, the steps' follows its figure")
    func tracks() throws {
        let done = snapshot(steps: 4_000, minutes: 29, walked: true)
        #expect(GoalTrack.todayMinutes(done).fill == 1)
        let steps = try #require(GoalTrack.todaySteps(done).fill)
        #expect(steps == 0.5)
        let pending = try #require(GoalTrack.todayMinutes(snapshot(minutes: 15)).fill)
        #expect(pending == 0.5)
    }
}
