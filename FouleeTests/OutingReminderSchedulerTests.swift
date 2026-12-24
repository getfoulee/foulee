import Dependencies
import FouleeDomain
import Foundation
import Testing
import UserNotifications
@testable import Foulee

@Suite("OutingReminderScheduler")
struct OutingReminderSchedulerTests {
    @Test("Reminder time is exactly 10 minutes before window start")
    func reminderTimeLead() {
        let time = OutingReminderScheduler.reminderTime(
            forWindowStart: TimeOfDay(hour: 12, minute: 0)
        )
        #expect(time == TimeOfDay(hour: 11, minute: 50))
    }

    @Test("Reminder time clamps to 00:00 if window start is earlier than the lead")
    func reminderTimeClamp() {
        let time = OutingReminderScheduler.reminderTime(
            forWindowStart: TimeOfDay(hour: 0, minute: 5)
        )
        #expect(time == TimeOfDay(hour: 0, minute: 0))
    }

    @Test("Produces exactly one reminder per active day, sorted Mon → Sun")
    func remindersPerActiveDay() {
        let prefs = UserPreferences(defaults: cleanDefaults())
        prefs.activeDays = [.tuesday, .friday, .monday]
        prefs.timeSlotEnabled = true
        prefs.walkWindowStart = TimeOfDay(hour: 12, minute: 30)

        let reminders = OutingReminderScheduler.reminders(for: prefs)

        #expect(reminders.map(\.weekday) == [.monday, .tuesday, .friday])
        #expect(reminders.allSatisfy { $0.time == TimeOfDay(hour: 12, minute: 20) })
        #expect(reminders.map(\.identifier).count == Set(reminders.map(\.identifier)).count)
    }

    @Test("Sync sends the computed schedule to the notifications client")
    func syncCallsClient() async {
        let captured = LockedRef<[OutingReminder]>([])
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_716_897_600))
            $0.notifications = NotificationsClient(
                requestAuthorization: { true },
                replaceOutingReminders: { captured.set($0) },
                scheduleSnooze: { _ in }
            )
        } operation: {
            let prefs = UserPreferences(defaults: cleanDefaults())
            prefs.activeDays = [.monday, .wednesday]
            prefs.timeSlotEnabled = true
            prefs.walkWindowStart = TimeOfDay(hour: 12, minute: 0)

            let scheduler = OutingReminderScheduler()
            await scheduler.sync(with: prefs)

            #expect(captured.value.map(\.weekday) == [.monday, .wednesday])
            #expect(captured.value.allSatisfy { $0.time == TimeOfDay(hour: 11, minute: 50) })
        }
    }

    @Test("Disabling notifications produces an empty schedule")
    func disabledFlagEmptiesSchedule() {
        let prefs = UserPreferences(defaults: cleanDefaults())
        prefs.notificationsEnabled = false
        prefs.activeDays = [.monday, .tuesday]
        #expect(OutingReminderScheduler.reminders(for: prefs).isEmpty)
    }

    @Test("A throwing client is swallowed at the scheduler boundary")
    func syncSwallowsErrors() async {
        nonisolated struct Boom: Error {}
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_716_897_600))
            $0.notifications = NotificationsClient(
                requestAuthorization: { true },
                replaceOutingReminders: { _ in throw Boom() },
                scheduleSnooze: { _ in }
            )
        } operation: {
            let prefs = UserPreferences(defaults: cleanDefaults())
            await OutingReminderScheduler().sync(with: prefs)
            // No assertion needed: the test passes by not propagating.
        }
    }

    @Test("Sync requests notification authorization when reminders are enabled")
    func syncRequestsAuthorizationWhenEnabled() async {
        let requested = LockedRef<Bool>(false)
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_716_897_600))
            $0.notifications = NotificationsClient(
                requestAuthorization: { requested.set(true); return true },
                replaceOutingReminders: { _ in },
                scheduleSnooze: { _ in }
            )
        } operation: {
            let defaults = cleanDefaults()
            let prefs = UserPreferences(defaults: defaults)
            prefs.notificationsEnabled = true
            // Not before the first session (#757).
            await OutingReminderScheduler().sync(with: prefs)
            #expect(!requested.value)
            NotificationPromptGate.open(defaults)
            await OutingReminderScheduler().sync(with: prefs)
            #expect(requested.value)
        }
    }

    @Test("Sync does not prompt when reminders are disabled")
    func syncSkipsAuthorizationWhenDisabled() async {
        let requested = LockedRef<Bool>(false)
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_716_897_600))
            $0.notifications = NotificationsClient(
                requestAuthorization: { requested.set(true); return true },
                replaceOutingReminders: { _ in },
                scheduleSnooze: { _ in }
            )
        } operation: {
            let prefs = UserPreferences(defaults: cleanDefaults())
            prefs.notificationsEnabled = false
            await OutingReminderScheduler().sync(with: prefs)
            #expect(!requested.value)
        }
    }

    @Test("A reminder put off reaches the client, and says when it will fire")
    func snoozeForwardsInterval() async {
        let captured = LockedRef<TimeInterval?>(nil)
        let now = Date(timeIntervalSince1970: 1_716_897_600)
        await withDependencies {
            $0.date = .constant(now)
            $0.notifications = NotificationsClient(
                requestAuthorization: { true },
                authorizationStatus: { .authorized },
                replaceOutingReminders: { _ in },
                scheduleSnooze: { interval in captured.set(interval) }
            )
        } operation: {
            let firesAt = await OutingReminderScheduler().snooze(after: 1_800)
            #expect(captured.value == 1_800)
            #expect(firesAt == now.addingTimeInterval(1_800))
        }
    }

    /// #1586: « Plus tard » confirmed a reminder iOS would never deliver.
    @Test(
        "Nothing is put off, and nothing confirmed, while iOS does not let Foulée notify",
        arguments: [UNAuthorizationStatus.notDetermined, .denied]
    )
    func snoozeNeedsPermission(status: UNAuthorizationStatus) async {
        let captured = LockedRef<TimeInterval?>(nil)
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_716_897_600))
            $0.notifications = NotificationsClient(
                requestAuthorization: { false },
                authorizationStatus: { status },
                replaceOutingReminders: { _ in },
                scheduleSnooze: { interval in captured.set(interval) }
            )
        } operation: {
            let firesAt = await OutingReminderScheduler().snooze(after: 1_800)
            #expect(firesAt == nil)
            #expect(captured.value == nil)
        }
    }

    @Test("A reminder iOS refused to schedule is not confirmed")
    func snoozeSwallowsErrors() async {
        nonisolated struct Boom: Error {}
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_716_897_600))
            $0.notifications = NotificationsClient(
                requestAuthorization: { true },
                authorizationStatus: { .authorized },
                replaceOutingReminders: { _ in },
                scheduleSnooze: { _ in throw Boom() }
            )
        } operation: {
            let firesAt = await OutingReminderScheduler().snooze(after: 30)
            #expect(firesAt == nil)
        }
    }

    private func cleanDefaults() -> UserDefaults {
        let suiteName = "foulee-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
