import Dependencies
import FouleeDomain
import Foundation

/// Computes the set of `OutingReminder`s implied by the current
/// `UserPreferences` and pushes them to `NotificationsClient`. Pure logic
/// helpers (`reminders(for:)`, `reminderTime(forWindowStart:)`) are
/// `static` so they can be unit-tested without spinning up the client.
struct OutingReminderScheduler {
    @Dependency(\.notifications) private var notifications

    /// Minutes before `walkWindowStart` the reminder fires.
    static let leadMinutes = 10

    /// Build the reminder time (start − 10 min, clamped to the same hour
    /// when the subtraction would cross midnight backwards).
    static func reminderTime(forWindowStart start: TimeOfDay) -> TimeOfDay {
        let raw = max(start.rawMinutes - leadMinutes, 0)
        return TimeOfDay(rawMinutes: raw)
    }

    /// Produce one reminder per active day of the week. On the main actor
    /// (the module default) because `UserPreferences` is main-isolated. Returns an empty array when the
    /// user has flipped notifications off — the live client then wipes the
    /// pending queue on the next `sync(with:)`.
    ///
    /// Without a time slot (#929) there is no start to remind before.
    static func reminders(for preferences: UserPreferences) -> [OutingReminder] {
        guard preferences.notificationsEnabled, let slot = preferences.timeSlot else { return [] }
        let time = reminderTime(forWindowStart: slot.lowerBound)
        return preferences.activeDays
            .sorted(by: { $0.rawValue < $1.rawValue })
            .map { day in
                OutingReminder(weekday: day, time: time)
            }
    }

    /// Push the current preferences' implied schedule to iOS. Safe to call
    /// repeatedly — the client replaces the previous Foulée requests.
    /// Single error boundary: a denied authorization (or any scheduling
    /// hiccup) is absorbed here; the Settings screen exposes the toggle
    /// the user would actually use to recover.
    func sync(with preferences: UserPreferences) async {
        // Ensure notification permission when reminders are on (idempotent —
        // no re-prompt once the user has decided).
        // Not before the first session, though (#757).
        if preferences.notificationsEnabled, NotificationPromptGate.isOpen(preferences.defaults) {
            _ = try? await notifications.requestAuthorization()
        }
        let reminders = Self.reminders(for: preferences)
        do {
            try await notifications.replaceOutingReminders(reminders)
        } catch {
            // Intentionally silent: there is no UX surface for a scheduling
            // failure at the moment the app launches.
        }
    }

    /// Add a one-shot reminder in `interval` seconds (bell-menu "Plus tard"
    /// actions). Independent of the recurring weekly schedule. Errors are
    /// absorbed — the bell visually flips to confirm the tap, that's the
    /// only feedback the user needs.
    func snooze(after interval: TimeInterval) async {
        do {
            try await notifications.scheduleSnooze(interval)
        } catch {
            // Silent on purpose, see comment on `sync(with:)`.
        }
    }
}
