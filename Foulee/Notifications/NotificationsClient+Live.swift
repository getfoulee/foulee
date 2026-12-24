import FouleeDomain
import FouleeHealth
import Foundation
@preconcurrency import UserNotifications

nonisolated extension NotificationsClient {
    /// `UNUserNotificationCenter`-backed implementation. `replaceOutingReminders`
    /// always wipes the previous Foulée requests first so the user's pending
    /// queue can't drift out of sync with their preferences.
    static let liveValue: NotificationsClient = {
        let center = UNUserNotificationCenter.current()
        return NotificationsClient(
            requestAuthorization: {
                try await center.requestAuthorization(options: [.alert, .sound, .badge])
            },
            authorizationStatus: {
                await center.notificationSettings().authorizationStatus
            },
            replaceOutingReminders: { reminders in
                let existing = await center.pendingNotificationRequests()
                let toRemove = existing
                    .map(\.identifier)
                    .filter { $0.hasPrefix(OutingReminder.identifierPrefix) }
                center.removePendingNotificationRequests(withIdentifiers: toRemove)

                for reminder in reminders {
                    try await center.add(outingRequest(for: reminder))
                }
            },
            replaceOutingRemindersOfWeekday: { weekday, reminders in
                let existing = await center.pendingNotificationRequests()
                let toRemove = existing
                    .map(\.identifier)
                    .filter { $0.hasPrefix(OutingReminder.identifierPrefix(for: weekday)) }
                center.removePendingNotificationRequests(withIdentifiers: toRemove)

                for reminder in reminders {
                    try await center.add(outingRequest(for: reminder))
                }
            },
            scheduleSnooze: { interval in
                let content = UNMutableNotificationContent()
                content.title = "Foulée"
                content.body = OutingReminder.body
                content.sound = .default

                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: interval,
                    repeats: false
                )
                let request = UNNotificationRequest(
                    identifier: "foulee.walk.snooze.\(Date().timeIntervalSince1970)",
                    content: content,
                    trigger: trigger
                )
                try await center.add(request)
            },
            configureHydrationCategory: { snoozeMinutes in
                center.setNotificationCategories([HydrationNotificationCategory.make(snoozeMinutes: snoozeMinutes)])
            },
            replaceHydrationReminders: { plan, today in
                let existing = await center.pendingNotificationRequests()
                let toRemove = existing
                    .map(\.identifier)
                    .filter { $0.hasPrefix(HydrationNotification.reminderPrefix) }
                center.removePendingNotificationRequests(withIdentifiers: toRemove)

                for reminder in plan.requests {
                    let content = UNMutableNotificationContent()
                    content.title = HydrationNotification.title
                    content.body = HydrationNotification.body
                    content.sound = .default
                    content.categoryIdentifier = HydrationNotification.category

                    let trigger = UNCalendarNotificationTrigger(
                        dateMatching: reminder.dateComponents(today: today),
                        repeats: reminder.repeats
                    )
                    let request = UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
                    try await center.add(request)
                }
            },
            scheduleHydrationSnooze: { interval in
                let content = UNMutableNotificationContent()
                content.title = HydrationNotification.title
                content.body = HydrationNotification.snoozeBody
                content.sound = .default
                content.categoryIdentifier = HydrationNotification.category

                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(HydrationNotification.snoozePrefix)\(Date().timeIntervalSince1970)",
                    content: content,
                    trigger: trigger
                )
                try await center.add(request)
            },
            replaceRecapReminders: { kinds in
                let existing = await center.pendingNotificationRequests()
                let toRemove = existing
                    .map(\.identifier)
                    .filter { $0.hasPrefix(RecapNotification.prefix) }
                center.removePendingNotificationRequests(withIdentifiers: toRemove)

                for kind in kinds {
                    let content = UNMutableNotificationContent()
                    content.title = RecapNotification.title(for: kind)
                    content.body = RecapNotification.body(for: kind)
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(
                        dateMatching: RecapNotification.trigger(for: kind),
                        repeats: true
                    )
                    let request = UNNotificationRequest(
                        identifier: RecapNotification.identifier(for: kind),
                        content: content,
                        trigger: trigger
                    )
                    try await center.add(request)
                }
            },
            scheduleSessionNotice: { notice in
                let content = UNMutableNotificationContent()
                content.title = notice.title
                content.body = notice.body
                content.sound = .default
                content.userInfo = SessionNotification.userInfo(for: notice)
                // A notice is due a minute after the outing is seen; one read
                // late is due now, and iOS refuses an interval of zero.
                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: max(notice.fireAt.timeIntervalSinceNow, 1),
                    repeats: false
                )
                let request = UNNotificationRequest(identifier: notice.identifier, content: content, trigger: trigger)
                try await center.add(request)
            }
        )
    }()
}

/// A weekly repeat on the reminder's weekday, or a one-off on its `onlyOn` day.
nonisolated private func outingRequest(for reminder: OutingReminder) -> UNNotificationRequest {
    let content = UNMutableNotificationContent()
    content.title = "Foulée"
    content.body = reminder.body
    content.sound = .default

    var components = reminder.onlyOn ?? DateComponents(weekday: appleWeekday(from: reminder.weekday))
    components.hour = reminder.time.hour
    components.minute = reminder.time.minute

    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: reminder.onlyOn == nil)
    return UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
}

/// Foulée's `Weekday` is Mon = 1, Apple's is Sun = 1. Translate.
nonisolated private func appleWeekday(from day: Weekday) -> Int {
    switch day {
    case .sunday: 1
    case .monday: 2
    case .tuesday: 3
    case .wednesday: 4
    case .thursday: 5
    case .friday: 6
    case .saturday: 7
    }
}
