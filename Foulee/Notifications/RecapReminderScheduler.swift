import Dependencies
import FouleeDomain
import Foundation

/// Keeps the recap notifications in step with the preference (issue #344).
struct RecapReminderScheduler {
    @Dependency(\.notifications) private var notifications
    @Dependency(\.reminderQueue) private var reminderQueue

    /// The recaps to announce: both, or none.
    static func kinds(for preferences: UserPreferences) -> [RecapPeriod.Kind] {
        preferences.recapNotificationsEnabled ? RecapPeriod.Kind.allCases : []
    }

    /// Safe to call repeatedly: the requests are replaced only when the
    /// preference or the permission changed (`ReminderQueue`).
    /// Failures are absorbed, like the walk reminders': the toggle in Réglages
    /// is the user's recourse.
    func sync(with preferences: UserPreferences) async {
        let kinds = Self.kinds(for: preferences)
        // Not before the first session (#757).
        if !kinds.isEmpty, NotificationPromptGate.isOpen(preferences.defaults) {
            _ = try? await notifications.requestAuthorization()
        }
        let notifications = notifications
        await reminderQueue.replace(.recap, from: {
            ReminderInputs(authorization: await notifications.authorizationStatus(), recaps: kinds)
        }, with: { try await notifications.replaceRecapReminders($0.recaps) })
    }
}
