import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite struct HydrationReminderSchedulerTests {
    /// A throwaway suite so `lastDrinkToday` tests don't touch real prefs.
    private func scratchDefaults() -> UserDefaults {
        UserDefaults(suiteName: "test.hydration.\(UUID().uuidString)")!
    }

    // MARK: - Daily reset of the shifted grid

    @Test func lastDrinkFromTodayShiftsTheGrid() {
        let defaults = scratchDefaults()
        let now = Date(timeIntervalSince1970: 1_000_000)
        // A glass 40 min before "now".
        defaults.set(now.addingTimeInterval(-40 * 60).timeIntervalSince1970,
                     forKey: HydrationReminderScheduler.lastDrinkKey)
        #expect(HydrationReminderScheduler.lastDrinkToday(defaults: defaults, now: now) != nil)
    }

    @Test func lastDrinkFromYesterdayIsIgnored() {
        // The core of the daily-reset fix: a glass logged yesterday must NOT
        // keep shifting today's grid — lastDrinkToday returns nil, so
        // times(for:) falls back to the standard grid.
        let defaults = scratchDefaults()
        let now = Date(timeIntervalSince1970: 1_000_000)
        defaults.set(now.addingTimeInterval(-26 * 3_600).timeIntervalSince1970,
                     forKey: HydrationReminderScheduler.lastDrinkKey)
        #expect(HydrationReminderScheduler.lastDrinkToday(defaults: defaults, now: now) == nil)
    }

    @Test func noDrinkStampIsIgnored() {
        let defaults = scratchDefaults()
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(HydrationReminderScheduler.lastDrinkToday(defaults: defaults, now: now) == nil)
    }

    // MARK: - The plan sent to the client

    /// Today at `hour`:`minute` on the device's clock, the one the scheduler
    /// reads the time of day from.
    private func today(_ hour: Int, _ minute: Int) throws -> Date {
        try #require(Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date(timeIntervalSince1970: 1_800_000_000)))
    }

    @Test func aGlassSendsTodaysShiftedRemindersAndTheGridOfTheNextDays() async throws {
        let defaults = scratchDefaults()
        defaults.set(true, forKey: PreferenceKeys.hydrationEnabled)
        defaults.set(true, forKey: PreferenceKeys.hydrationRemindersEnabled)
        let now = try today(14, 10)
        let sent = LockedRef<[(plan: HydrationReminderPlan, today: Date)]>([])

        await withDependencies {
            $0.notifications.replaceHydrationReminders = { plan, today in sent.set(sent.value + [(plan, today)]) }
        } operation: {
            await HydrationReminderScheduler().recordDrinkAndReschedule(defaults: defaults, now: now)
        }

        let call = try #require(sent.value.first)
        #expect(call.today == now)
        // Every 2 h from 9:00 to 21:00 by default: 16:10 today only, 9:00
        // every day, 15:00 from tomorrow.
        let requests = call.plan.requests
        #expect(requests.contains(.init(time: TimeOfDay(hour: 16, minute: 10), recurrence: .once(daysFromToday: 0))))
        #expect(requests.contains(.init(time: TimeOfDay(hour: 9, minute: 0), recurrence: .daily)))
        #expect(requests.contains(.init(time: TimeOfDay(hour: 15, minute: 0), recurrence: .weekly(daysFromToday: 1))))
        #expect(!requests.contains { $0.time == TimeOfDay(hour: 15, minute: 0) && $0.recurrence == .daily })
    }

    @Test func theNextDaysSyncSendsThePlainGridAgain() async throws {
        let defaults = scratchDefaults()
        let preferences = UserPreferences(defaults: defaults)
        preferences.hydrationEnabled = true
        preferences.hydrationRemindersEnabled = true
        let now = try today(8, 0)
        // Yesterday's glass.
        defaults.set(now.addingTimeInterval(-18 * 3_600).timeIntervalSince1970, forKey: HydrationReminderScheduler.lastDrinkKey)

        let plan = HydrationReminderScheduler.plan(for: preferences.snapshot, defaults: defaults, now: now)

        #expect(plan.requests.count == 7)
        #expect(plan.requests.allSatisfy { $0.recurrence == .daily })
    }

    @Test func remindersOffSendAnEmptyPlan() {
        let defaults = scratchDefaults()
        let preferences = UserPreferences(defaults: defaults)
        preferences.hydrationEnabled = true
        preferences.hydrationRemindersEnabled = false
        let plan = HydrationReminderScheduler.plan(
            for: preferences.snapshot,
            defaults: defaults,
            now: Date(timeIntervalSince1970: 1_000_000)
        )
        #expect(plan.requests.isEmpty)
    }

    // MARK: - Background water delivery (widget / Watch / third-party glasses)

    @Test func waterIncreaseTriggersReschedule() {
        #expect(HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: 250, currentML: 500, remindersEnabled: true
        ))
    }

    @Test func recentInAppDrinkDebouncesTheObserverEcho() {
        // The in-app path already rescheduled for its own write seconds ago —
        // the observer echo must not race a second replace of the same grid.
        #expect(!HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: 250, currentML: 500, remindersEnabled: true, lastDrinkAge: 5
        ))
    }

    @Test func anOldDrinkStampDoesNotBlockTheReshift() {
        #expect(HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: 250, currentML: 500, remindersEnabled: true,
            lastDrinkAge: HydrationReminderScheduler.ownWriteDebounce + 1
        ))
    }

    @Test func firstGlassOfTheDayCountsAsIncreaseFromZero() {
        // previousML nil = nothing recorded today (new day / first launch).
        #expect(HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: nil, currentML: 250, remindersEnabled: true
        ))
    }

    @Test func unchangedTotalDoesNotReschedule() {
        // The observer's initial fire at registration, or the wake for the
        // app's own write after the tracker already recorded it.
        #expect(!HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: 500, currentML: 500, remindersEnabled: true
        ))
    }

    @Test func deletedSampleDoesNotReschedule() {
        #expect(!HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: 500, currentML: 250, remindersEnabled: true
        ))
    }

    @Test func failedReadDoesNotReschedule() {
        #expect(!HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: 250, currentML: nil, remindersEnabled: true
        ))
    }

    @Test func disabledRemindersNeverReschedule() {
        #expect(!HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: 0, currentML: 250, remindersEnabled: false
        ))
    }
}
