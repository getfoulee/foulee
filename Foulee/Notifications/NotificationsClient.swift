import Dependencies
import FouleeDomain
import Foundation
import UserNotifications

/// Recurring weekly reminder description — one notification per `Weekday`
/// firing at `time` local. Identifier is derived so reschedules are
/// idempotent (replacing the old request for the same day).
nonisolated struct OutingReminder: Equatable, Sendable {
    var weekday: Weekday
    var time: TimeOfDay
    var kind: Kind = .beforeSlot
    /// Set when the reminder is a one-off on that day rather than a weekly
    /// repeat: the evening reminder of a day whose goal is already reached
    /// skips today and comes back on the same weekday of the coming weeks
    /// (#932).
    var onlyOn: DateComponents?

    /// What the reminder precedes.
    nonisolated enum Kind: Sendable {
        /// 10 min before the time slot.
        case beforeSlot
        /// The evening, without a time slot, while the day's goal is not reached.
        case evening
    }

    /// Every outing reminder's identifier starts with this.
    static let identifierPrefix = "foulee.walk.reminder."

    /// What the identifiers of a weekday's reminders start with, the weekly
    /// repeat and the one-offs alike: a weekday is one digit.
    static func identifierPrefix(for weekday: Weekday) -> String {
        "\(identifierPrefix)\(weekday.rawValue)"
    }

    /// One per weekday for the weekly repeat whatever the kind, so a
    /// reschedule always replaces the request it supersedes; one per day for
    /// the one-offs.
    var identifier: String {
        let weekly = Self.identifierPrefix(for: weekday)
        guard let onlyOn, let year = onlyOn.year, let month = onlyOn.month, let day = onlyOn.day else { return weekly }
        return "\(weekly).\(year)-\(month)-\(day)"
    }

    /// No activity and no time of day (#222): one body has to serve marche,
    /// course and les deux, and it lands 10 min before a window the user chose
    /// themselves. Also the body of a snoozed reminder.
    static var body: String { String(localized: "C'est l'heure de bouger — ta séance t'attend.") }

    /// The evening one says why it came: the goal is not reached yet (#932).
    static var eveningBody: String {
        String(localized: "Ton objectif du jour t'attend : il est encore temps de bouger.")
    }

    var body: String { kind == .evening ? Self.eveningBody : Self.body }
}

/// Wrapper over `UNUserNotificationCenter` with the operations the app
/// actually needs. Async/throws bubble up to the scheduler boundary; no
/// per-call try/catch sprinkled.
nonisolated struct NotificationsClient: Sendable {
    var requestAuthorization: @Sendable () async throws -> Bool

    /// Current system-level authorization, so the UI can tell "enabled in
    /// prefs" apart from "denied in iOS Settings".
    var authorizationStatus: @Sendable () async -> UNAuthorizationStatus
        = { .notDetermined }

    var replaceOutingReminders: @Sendable (_ reminders: [OutingReminder]) async throws -> Void

    /// Replace one weekday's outing reminders, leaving the other days': the
    /// evening reminder a background wake moves to the coming weeks once the
    /// goal is reached (#932).
    var replaceOutingRemindersOfWeekday: @Sendable (_ weekday: Weekday, _ reminders: [OutingReminder]) async throws -> Void
        = { _, _ in }

    /// One-shot reminder fired after `interval` seconds, independent of
    /// the recurring weekly schedule. Used by the bell "snooze" menu so
    /// the user can postpone today's walk without touching the rest of
    /// their schedule.
    var scheduleSnooze: @Sendable (_ after: TimeInterval) async throws -> Void

    /// Register the hydration notification category + its two actions
    /// ("J'ai bu" / "Rappelle-moi dans `snoozeMinutes` min"). Re-called when
    /// the snooze duration changes so the button label stays accurate.
    var configureHydrationCategory: @Sendable (_ snoozeMinutes: Int) async -> Void
        = { _ in }

    /// Replace the pending hydration reminders with the plan's requests,
    /// `today` being the day the plan was made on. An empty plan wipes them.
    var replaceHydrationReminders: @Sendable (_ plan: HydrationReminderPlan, _ today: Date) async throws -> Void
        = { _, _ in }

    /// One-shot hydration reminder fired after `interval` seconds — the
    /// "Rappelle-moi" notification action.
    var scheduleHydrationSnooze: @Sendable (_ after: TimeInterval) async throws -> Void
        = { _ in }

    /// Replace the recap notifications (issue #344) with one repeating request
    /// per kind. An empty array wipes them.
    var replaceRecapReminders: @Sendable (_ kinds: [RecapPeriod.Kind]) async throws -> Void
        = { _ in }

    /// Schedule the notification of an outing that just landed (issue #529),
    /// replacing a pending one under the same identifier.
    var scheduleSessionNotice: @Sendable (_ notice: SessionNotice) async throws -> Void
        = { _ in }
}

nonisolated extension NotificationsClient: DependencyKey {
    static let previewValue = NotificationsClient(
        requestAuthorization: { true },
        authorizationStatus: { .authorized },
        replaceOutingReminders: { _ in },
        scheduleSnooze: { _ in }
    )

    static let testValue = NotificationsClient(
        requestAuthorization: { false },
        replaceOutingReminders: { _ in },
        scheduleSnooze: { _ in }
    )
}

nonisolated extension DependencyValues {
    var notifications: NotificationsClient {
        get { self[NotificationsClient.self] }
        set { self[NotificationsClient.self] = newValue }
    }
}
