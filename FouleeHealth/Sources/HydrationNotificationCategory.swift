import FouleeDomain
import Foundation
import UserNotifications

/// The hydration reminder's category, built the same way on the iPhone and
/// on the watch (#1068): the same two actions, the same titles, the same
/// snooze delay, so a reminder reads alike on both.
nonisolated public enum HydrationNotificationCategory {
    /// `.foreground`: the action brings the app up with a valid window scene.
    /// Without it iOS handles the tap in a "Non UI" background launch, then
    /// asserts trying to snapshot the sceneless app for state restoration.
    public static func make(snoozeMinutes: Int) -> UNNotificationCategory {
        let drank = UNNotificationAction(
            identifier: HydrationNotification.drankAction,
            title: HydrationNotification.drankActionTitle,
            options: [.foreground]
        )
        let snooze = UNNotificationAction(
            identifier: HydrationNotification.snoozeAction,
            title: HydrationNotification.snoozeActionTitle(minutes: snoozeMinutes),
            options: [.foreground]
        )
        return UNNotificationCategory(
            identifier: HydrationNotification.category,
            actions: [drank, snooze],
            intentIdentifiers: [],
            options: []
        )
    }
}
