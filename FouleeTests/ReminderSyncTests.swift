import Dependencies
import FouleeDomain
import Foundation
import Testing
import UserNotifications
@testable import Foulee

/// The reminders are replaced when what they are made from changed, and one
/// set at a time (#1585).
@Suite("Reminder sync")
struct ReminderSyncTests {
    private let noon = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        .addingTimeInterval(12 * 3_600)

    /// What reached iOS.
    nonisolated private final class Center: Sendable {
        let outing = LockedRef<Int>(0)
        let hydration = LockedRef<[HydrationReminderPlan]>([])
        let recap = LockedRef<Int>(0)
        let weekday = LockedRef<Int>(0)
        let authorization = LockedRef<UNAuthorizationStatus>(.authorized)
        let now: LockedRef<Date>

        init(now: Date) {
            self.now = LockedRef(now)
        }
    }

    private func defaults() -> UserDefaults {
        let name = "reminder-sync-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func preferences(_ defaults: UserDefaults) -> UserPreferences {
        let preferences = UserPreferences(defaults: defaults)
        preferences.activeDays = [.monday, .tuesday]
        preferences.notificationsEnabled = true
        preferences.hydrationEnabled = true
        preferences.hydrationRemindersEnabled = true
        return preferences
    }

    private func withCenter(_ body: (Center) async throws -> Void) async rethrows {
        let center = Center(now: noon)
        try await withDependencies {
            $0.date = DateGenerator { center.now.value }
            $0.notifications.authorizationStatus = { center.authorization.value }
            $0.notifications.replaceOutingReminders = { _ in center.outing.set(center.outing.value + 1) }
            $0.notifications.replaceOutingRemindersOfWeekday = { _, _ in center.weekday.set(center.weekday.value + 1) }
            $0.notifications.replaceHydrationReminders = { plan, _ in center.hydration.set(center.hydration.value + [plan]) }
            $0.notifications.replaceRecapReminders = { _ in center.recap.set(center.recap.value + 1) }
        } operation: {
            try await body(center)
        }
    }

    /// The three syncs of a return to the foreground.
    private func sync(_ preferences: UserPreferences) async {
        await OutingReminderScheduler().sync(with: preferences)
        await HydrationReminderScheduler().sync(with: preferences)
        await RecapReminderScheduler().sync(with: preferences)
    }

    @Test("A return to the foreground with nothing changed adds no request")
    func unchanged() async {
        await withCenter { center in
            let preferences = preferences(defaults())
            await sync(preferences)
            await sync(preferences)
            await sync(preferences)
            #expect(center.outing.value == 1)
            #expect(center.hydration.value.count == 1)
            #expect(center.recap.value == 1)
        }
    }

    @Test("A preference that changes a schedule replaces that set alone")
    func changedPreference() async {
        await withCenter { center in
            let preferences = preferences(defaults())
            await sync(preferences)
            preferences.activeDays = [.monday, .tuesday, .friday]
            await sync(preferences)
            #expect(center.outing.value == 2)
            #expect(center.hydration.value.count == 1)
            #expect(center.recap.value == 1)

            preferences.hydrationIntervalMinutes = 60
            await sync(preferences)
            #expect(center.outing.value == 2)
            #expect(center.hydration.value.count == 2)
        }
    }

    /// Granted in Réglages or in iOS Settings: no preference changes, yet
    /// the requests refused before must go in (#394).
    @Test("A permission that changed replaces every set")
    func permissionChanged() async {
        await withCenter { center in
            center.authorization.set(.denied)
            let preferences = preferences(defaults())
            await sync(preferences)
            center.authorization.set(.authorized)
            await sync(preferences)
            #expect(center.outing.value == 2)
            #expect(center.hydration.value.count == 2)
            #expect(center.recap.value == 2)
        }
    }

    /// The plan made after a glass dates some of its requests: the next day
    /// the grid is plain again.
    @Test("A new day replaces the water's reminders, the same plan or not")
    func newDay() async {
        await withCenter { center in
            let preferences = preferences(defaults())
            await sync(preferences)
            center.now.set(noon.addingTimeInterval(24 * 3_600))
            await sync(preferences)
            #expect(center.hydration.value.count == 2)
            #expect(center.hydration.value.first == center.hydration.value.last)
            #expect(center.recap.value == 1)
        }
    }

    @Test("A glass shifts the grid once, and the sync that follows adds nothing")
    func glassThenSync() async {
        await withCenter { center in
            let defaults = defaults()
            let preferences = preferences(defaults)
            await sync(preferences)
            await HydrationReminderScheduler().recordDrinkAndReschedule(defaults: defaults, now: noon)
            #expect(center.hydration.value.count == 2)
            #expect(center.hydration.value.first != center.hydration.value.last)
            await sync(preferences)
            #expect(center.hydration.value.count == 2)
        }
    }

    /// The return to the foreground and a glass logged at the same moment:
    /// whichever is asked last is made from the glass.
    @Test("A sync and a glass at once leave the plan made from the glass")
    func glassDuringSync() async throws {
        try await withCenter { center in
            let defaults = defaults()
            let preferences = preferences(defaults)
            let scheduler = HydrationReminderScheduler()
            async let synced: Void = scheduler.sync(with: preferences)
            let stored = UncheckedSendableBox(defaults)
            let noon = noon
            async let drunk = scheduler.recordDrinkAndReschedule(defaults: stored.value, now: noon)
            _ = await (synced, drunk)

            let last = try #require(center.hydration.value.last)
            #expect(last == HydrationReminderScheduler.plan(for: preferences.snapshot, defaults: defaults, now: noon))
            #expect(last != HydrationReminderPlan.make(
                start: preferences.hydrationWindowStart,
                end: preferences.hydrationWindowEnd,
                intervalMinutes: preferences.hydrationIntervalMinutes,
                lastDrink: nil,
                now: TimeOfDay(date: noon)
            ))
        }
    }

    @Test("An evening reminder a wake moved is put back in step by the next sync")
    func movedByAWake() async {
        await withCenter { center in
            let defaults = defaults()
            let preferences = preferences(defaults)
            preferences.timeSlotEnabled = false
            await sync(preferences)
            // The goal reached on an active day, before the evening's hour.
            let weekday = Calendar.current.component(.weekday, from: noon)
            preferences.activeDays = Set(Weekday.allCases.filter { $0.calendarWeekday == weekday })
            await sync(preferences)
            let synced = center.outing.value

            await EveningReminderSkip.run(minutes: 500, now: noon, defaults: defaults)
            #expect(center.weekday.value == 1)
            await sync(preferences)
            #expect(center.outing.value == synced + 1)
            await sync(preferences)
            #expect(center.outing.value == synced + 1)
        }
    }
}
