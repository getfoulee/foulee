import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// #932: without a time slot, one reminder in the evening, only while the
/// day's goal is not reached.
@Suite("Evening reminder")
struct EveningReminderTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    /// Tuesday 2024-05-28, at `hour`:00 GMT.
    private func tuesday(at hour: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2024, month: 5, day: 28, hour: hour)))
    }

    private func preferences() -> UserPreferences {
        let suiteName = "foulee-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let preferences = UserPreferences(defaults: defaults)
        preferences.activeDays = [.monday, .tuesday]
        return preferences
    }

    @Test("Without a time slot, one evening reminder per active day, at 18:00 by default")
    func eveningByDefault() throws {
        let prefs = preferences()
        #expect(prefs.timeSlot == nil)

        let reminders = OutingReminderScheduler.reminders(for: prefs, now: try tuesday(at: 9), calendar: calendar)

        #expect(reminders.map(\.weekday) == [.monday, .tuesday])
        #expect(reminders.allSatisfy { $0.time == TimeOfDay(hour: 18, minute: 0) && $0.kind == .evening })
        #expect(reminders.allSatisfy { $0.onlyOn == nil })
        #expect(reminders.allSatisfy { $0.body == OutingReminder.eveningBody })
    }

    @Test("The evening reminder follows the hour picked in Réglages")
    func eveningHourAdjustable() throws {
        let prefs = preferences()
        prefs.eveningReminderTime = TimeOfDay(hour: 19, minute: 30)

        let reminders = OutingReminderScheduler.reminders(for: prefs, now: try tuesday(at: 9), calendar: calendar)

        #expect(reminders.allSatisfy { $0.time == TimeOfDay(hour: 19, minute: 30) })
    }

    /// The four Tuesdays after 2024-05-28.
    private let comingTuesdays = [
        DateComponents(year: 2024, month: 6, day: 4),
        DateComponents(year: 2024, month: 6, day: 11),
        DateComponents(year: 2024, month: 6, day: 18),
        DateComponents(year: 2024, month: 6, day: 25)
    ]

    @Test("Goal reached before the evening: today's reminder skips today and keeps the four coming weeks")
    func goalReachedSkipsToday() throws {
        let reminders = OutingReminderScheduler.reminders(
            for: preferences(),
            goalReachedToday: true,
            now: try tuesday(at: 9),
            calendar: calendar
        )

        // Without the app being opened, next week's Tuesday is not the last
        // one to have its reminder.
        #expect(reminders.filter { $0.weekday == .tuesday }.map(\.onlyOn) == comingTuesdays)
        #expect(reminders.filter { $0.weekday == .monday }.map(\.onlyOn) == [nil])
        #expect(Set(reminders.map(\.identifier)).count == reminders.count)
        // The weekly repeat goes with the weekday's requests when they are
        // replaced: every one of them starts with the weekday's prefix.
        let prefix = OutingReminder.identifierPrefix(for: .tuesday)
        #expect(reminders.filter { $0.weekday == .tuesday }.allSatisfy { $0.identifier.hasPrefix(prefix) })
        #expect(OutingReminder(weekday: .tuesday, time: TimeOfDay(hour: 18, minute: 0)).identifier == prefix)
    }

    @Test("Goal reached after the evening reminder: the weekly repeat stays")
    func goalReachedLate() throws {
        let reminders = OutingReminderScheduler.reminders(
            for: preferences(),
            goalReachedToday: true,
            now: try tuesday(at: 20),
            calendar: calendar
        )
        #expect(reminders.allSatisfy { $0.onlyOn == nil })
    }

    @Test("With a time slot, the reminders stay 10 minutes before it, goal or not")
    func slotUnchanged() throws {
        let prefs = preferences()
        prefs.timeSlotEnabled = true
        prefs.walkWindowStart = TimeOfDay(hour: 12, minute: 0)

        let reminders = OutingReminderScheduler.reminders(
            for: prefs,
            goalReachedToday: true,
            now: try tuesday(at: 9),
            calendar: calendar
        )

        #expect(reminders.allSatisfy { $0.time == TimeOfDay(hour: 11, minute: 50) && $0.kind == .beforeSlot })
        #expect(reminders.allSatisfy { $0.onlyOn == nil && $0.body == OutingReminder.body })
    }

    @Test("A background wake moves today's reminder only once the goal is reached on an active day")
    func backgroundSkip() throws {
        let now = try tuesday(at: 9)
        let evening = TimeOfDay(hour: 18, minute: 0)
        func skip(minutes: Int, days: Set<Weekday> = [.tuesday], time: TimeOfDay? = evening) -> [OutingReminder] {
            EveningReminderSkip.reminders(minutes: minutes, goal: 20, days: days, time: time, now: now, calendar: calendar)
        }

        let moved = skip(minutes: 25)
        #expect(moved.allSatisfy { $0.weekday == .tuesday })
        #expect(moved.map(\.onlyOn) == comingTuesdays)
        #expect(skip(minutes: 10).isEmpty)
        #expect(skip(minutes: 25, days: [.monday]).isEmpty)
        #expect(skip(minutes: 25, time: nil).isEmpty)
    }

    @Test("Only a background wake with reminders on and no time slot sees an evening reminder")
    func backgroundReadsPreferences() throws {
        let suiteName = "foulee-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // An install set up before #929: it has a slot.
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        #expect(PreferencesSnapshot(defaults: defaults).eveningReminder == nil)

        defaults.set(false, forKey: "preferences.timeSlotEnabled")
        #expect(PreferencesSnapshot(defaults: defaults).eveningReminder == TimeOfDay(hour: 18, minute: 0))

        defaults.set(false, forKey: "preferences.notificationsEnabled")
        #expect(PreferencesSnapshot(defaults: defaults).eveningReminder == nil)
    }

    @Test("Yesterday's minutes never count as today's goal")
    func goalReachedReadsToday() throws {
        let now = try tuesday(at: 9)
        var snapshot = WidgetSnapshot(
            steps: 0, stepsGoal: 6_000, minutes: 30, minutesGoal: 20,
            distanceKm: 0, calories: 0, streak: 0, day: calendar.startOfDay(for: now)
        )
        #expect(OutingReminderScheduler.goalReached(in: snapshot, goal: 20, now: now, calendar: calendar))
        #expect(!OutingReminderScheduler.goalReached(in: snapshot, goal: 40, now: now, calendar: calendar))

        snapshot.day = calendar.date(byAdding: .day, value: -1, to: snapshot.day ?? now)
        #expect(!OutingReminderScheduler.goalReached(in: snapshot, goal: 20, now: now, calendar: calendar))
        #expect(!OutingReminderScheduler.goalReached(in: nil, goal: 20, now: now, calendar: calendar))
    }
}
