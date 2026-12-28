import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// « Faire une pause » through the settings, the home and the reminders
/// (#753); its rule is tested in the kit.
@Suite("Streak pause in the app")
struct StreakPauseTests {
    private func preferences() throws -> UserPreferences {
        let preferences = UserPreferences(defaults: try #require(UserDefaults(suiteName: "test.pause.\(UUID().uuidString)")))
        preferences.activeDays = Set(Weekday.allCases)
        return preferences
    }

    private func pause(from first: Int, through last: Int, isOver: Bool = false) throws -> StreakPause {
        let today = CalendarDay(referenceNoon)
        return try #require(StreakPause(from: today.adding(first), through: today.adding(last), isOver: isOver))
    }

    @Test("Stored, read back by a background wake, and what iCloud brings is checked")
    func stored() throws {
        let defaults = try #require(UserDefaults(suiteName: "test.pause.\(UUID().uuidString)"))
        let preferences = UserPreferences(defaults: defaults)
        #expect(PreferencesSnapshot(defaults: defaults).streakPauses.isEmpty)
        preferences.streakPauses = [try pause(from: 0, through: 2)]
        preferences.streakGapAnswered = CalendarDay(referenceNoon)
        #expect(PreferencesSnapshot(defaults: defaults) == preferences.snapshot)

        let accepted = PreferenceStorage<[StreakPause]>.pauses.accepted
        #expect(accepted(["2026-12-28/2026-12-30", "nonsense"]) as? [String] == ["2026-12-28/2026-12-30"])
        #expect(accepted(3) == nil)
        let day = PreferenceStorage<CalendarDay?>.day.accepted
        #expect((day("") as? String)?.isEmpty == true)
        #expect(day("2026-12-28") as? String == "2026-12-28")
        #expect(day("tomorrow") == nil)
    }

    @Test("The home keeps the streak through a pause, and rests instead of counting minutes")
    func homeWhilePaused() async throws {
        let preferences = try preferences()
        preferences.streakPauses = [try pause(from: -2, through: 1)]
        await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics.dailyMinutes = StreakTestSupport.windowed { StreakTestSupport.walkedDays([3, 4, 5]) }
        } operation: {
            let store = TodayStore(recap: RecapStore())
            store.apply(preferences: preferences)
            await store.refresh()
            #expect(store.snapshot?.streak == 3)
            #expect(store.snapshot?.isPaused == true)
            #expect(store.snapshot?.gap == nil)
            #expect(store.snapshot.map { TodayGoalMessage($0, completion: .pending) } == .paused)
            #expect(store.widgetPublication(stored: nil)?.snapshot.pause == preferences.streakPauses.first)
            #expect(store.widgetPublication(stored: nil)?.watchPayload?.pause == preferences.streakPauses.first)
            #expect(store.settledPauses == preferences.streakPauses)
        }
    }

    @Test("A goal reached ends the pause, and nothing is settled before Santé has answered")
    func settledByTheGoal() async throws {
        let preferences = try preferences()
        preferences.streakPauses = [try pause(from: -2, through: 5)]
        let over = try pause(from: -2, through: -2, isOver: true)
        await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics.dailyMinutes = StreakTestSupport.windowed { StreakTestSupport.walkedDays([1, 3, 4]) }
        } operation: {
            let store = TodayStore(recap: RecapStore())
            store.apply(preferences: preferences)
            #expect(store.settledPauses == nil)
            await store.refresh()
            #expect(store.settledPauses == [over])
            #expect(store.snapshot?.streak == 3)
            #expect(store.snapshot?.isPaused == false)
        }
    }

    @Test("« Tu étais en pause ? »: a yes gives the streak back, a no is not asked again")
    func gap() async throws {
        let preferences = try preferences()
        try await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics.dailyMinutes = StreakTestSupport.windowed { StreakTestSupport.walkedDays([2, 3, 4]) }
        } operation: {
            let store = TodayStore(recap: RecapStore())
            store.apply(preferences: preferences)
            await store.refresh()
            #expect(store.snapshot?.streak == 0)
            let gap = try #require(store.snapshot?.gap)
            #expect(gap.mended == 3)

            preferences.streakGapAnswered = gap.pause.lastDay
            store.apply(preferences: preferences)
            #expect(store.snapshot?.gap == nil)
            #expect(store.snapshot?.streak == 0)

            preferences.streakGapAnswered = nil
            preferences.streakPauses.append(gap.pause)
            store.apply(preferences: preferences)
            #expect(store.snapshot?.gap == nil)
            #expect(store.snapshot?.streak == 3)
        }
    }

    // MARK: - Reminders

    private func reminders(_ pause: StreakPause, goalReachedToday: Bool = false, slot: Bool = true) throws -> [OutingReminder] {
        let preferences = try preferences()
        preferences.timeSlotEnabled = slot
        preferences.streakPauses = [pause]
        return OutingReminderScheduler.reminders(for: preferences, goalReachedToday: goalReachedToday, now: referenceNoon)
    }

    @Test(
        "No reminder on a paused day, every weekday still has one after it, and iOS's limit holds",
        arguments: [0, 2, 6, 29], [true, false]
    )
    func silenced(last: Int, slot: Bool) throws {
        let pause = try pause(from: 0, through: last)
        let reminders = try reminders(pause, slot: slot)
        #expect(Set(reminders.map(\.weekday)) == Set(Weekday.allCases))
        #expect(reminders.count <= OutingReminderScheduler.silencedBudget)
        #expect(Set(reminders.map(\.identifier)).count == reminders.count)
        let calendar = Calendar.current
        let paused = [pause].days()
        let weekdays = Set(paused.map { calendar.component(.weekday, from: $0) })
        for reminder in reminders {
            if let date = reminder.onlyOn.flatMap(calendar.date(from:)) {
                #expect(CalendarDay(date) > pause.lastDay)
            } else {
                #expect(!weekdays.contains(reminder.weekday.calendarWeekday))
            }
        }
    }

    @Test("The goal reached today brings the reminders back; a pause from tomorrow stays silent")
    func remindersAfterTheGoal() throws {
        #expect(try reminders(pause(from: 0, through: 6), goalReachedToday: true).allSatisfy { $0.onlyOn == nil })
        let ahead = try pause(from: 1, through: 7)
        let evenings = try reminders(ahead, goalReachedToday: true, slot: false)
        let paused = [ahead].days()
        #expect(!evenings.isEmpty)
        #expect(evenings.allSatisfy { reminder in
            reminder.onlyOn.flatMap(Calendar.current.date(from:)).map { !paused.contains(Calendar.current.startOfDay(for: $0)) } ?? false
        })
    }
}
