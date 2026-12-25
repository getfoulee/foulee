import Dependencies
import FouleeDomain
import Foundation

/// Turns the hydration prefs and today's last glass into a
/// `HydrationReminderPlan` and pushes it to `NotificationsClient`.
///
/// `nonisolated`: also driven from the background (water observer, notification
/// action); only the `UserPreferences` entry points stay on the main actor.
nonisolated struct HydrationReminderScheduler {
    @Dependency(\.notifications) private var notifications
    @Dependency(\.reminderQueue) private var reminderQueue
    @Dependency(\.date) private var date

    /// UserDefaults key holding the unix time of the last logged glass — used
    /// to shift the grid so a reminder never lands minutes after a drink.
    static let lastDrinkKey = "hydration.lastDrinkAt"

    /// Decision for the dietaryWater background observer: reshift only when
    /// today's total actually increased. `previousML` nil means no total was
    /// recorded today (new day, first launch) — treated as 0 so the day's
    /// first out-of-app glass still shifts the grid. `currentML` nil means
    /// the read failed (locked phone) — never shift on a guess. A decrease is
    /// a sample deletion, not a drink.
    /// The in-app and notification paths reschedule for their own write; the
    /// observer echo arrives seconds later and must not race a second,
    /// concurrent replace of the same grid.
    static let ownWriteDebounce: TimeInterval = 90

    static func shouldRescheduleAfterWaterDelivery(
        previousML: Int?,
        currentML: Int?,
        remindersEnabled: Bool,
        lastDrinkAge: TimeInterval? = nil
    ) -> Bool {
        guard remindersEnabled, let currentML else { return false }
        if let lastDrinkAge, lastDrinkAge < ownWriteDebounce { return false }
        return currentML > (previousML ?? 0)
    }

    /// The last logged glass as a time-of-day — only if it happened today
    /// (yesterday's drink must not shift today's grid).
    static func lastDrinkToday(defaults: UserDefaults = .standard, now: Date = .now) -> TimeOfDay? {
        let timestamp = defaults.double(forKey: lastDrinkKey)
        guard timestamp > 0 else { return nil }
        let date = Date(timeIntervalSince1970: timestamp)
        guard Calendar.current.isDate(date, inSameDayAs: now) else { return nil }
        return TimeOfDay(date: date)
    }

    /// The plan implied by the prefs: empty when hydration or its reminders
    /// are off (which wipes the pending queue on the next sync).
    @MainActor
    static func plan(for preferences: UserPreferences, now: Date) -> HydrationReminderPlan {
        guard preferences.hydrationEnabled, preferences.hydrationRemindersEnabled else { return HydrationReminderPlan() }
        return HydrationReminderPlan.make(
            start: preferences.hydrationWindowStart,
            end: preferences.hydrationWindowEnd,
            intervalMinutes: preferences.hydrationIntervalMinutes,
            lastDrink: lastDrinkToday(defaults: preferences.defaults, now: now),
            now: TimeOfDay(date: now)
        )
    }

    @MainActor
    func sync(with preferences: UserPreferences) async {
        await notifications.configureHydrationCategory(preferences.hydrationSnoozeMinutes)
        // Ensure notification permission when reminders are on (idempotent —
        // no re-prompt once the user has decided).
        // Not before the first session, though (#757).
        if preferences.hydrationEnabled, preferences.hydrationRemindersEnabled, NotificationPromptGate.isOpen(preferences.defaults) {
            _ = try? await notifications.requestAuthorization()
        }
        // A failure is silent on purpose: Settings exposes the toggle to
        // recover, and the next sync tries again.
        let now = date.now
        await replace(at: now) { @MainActor in Self.plan(for: preferences, now: now) }
    }

    /// Replace the pending reminders with `plan`'s, in turn with every other
    /// replacement and only when the plan, its day or the permission changed
    /// (`ReminderQueue`). The plan is made once the replacement before it is
    /// over: a glass logged meanwhile is in it.
    private func replace(at now: Date, with plan: @escaping @Sendable () async -> HydrationReminderPlan) async {
        let notifications = notifications
        await reminderQueue.replace(.hydration, from: {
            ReminderInputs(
                authorization: await notifications.authorizationStatus(),
                hydration: await plan(),
                day: Calendar.current.startOfDay(for: now)
            )
        }, with: { try await notifications.replaceHydrationReminders($0.hydration, now) })
    }

    /// Record a glass drunk *now* and shift today's grid so the next reminder
    /// lands a full interval later — instead of firing minutes after the
    /// drink. Reads the prefs straight from UserDefaults so it's callable from
    /// the background notification handler too (keys mirror `UserPreferences`).
    ///
    /// Returns the drink it replaced, so an undone glass can put it back.
    @discardableResult
    func recordDrinkAndReschedule(defaults: UserDefaults = .standard, now: Date = .now) async -> TimeInterval? {
        let previous = defaults.object(forKey: Self.lastDrinkKey) as? TimeInterval
        defaults.set(now.timeIntervalSince1970, forKey: Self.lastDrinkKey)
        await reschedule(defaults: defaults, now: now)
        return previous
    }

    /// An undone glass (issue #354): the last drink is the one before it
    /// again, or none, and the grid follows as if the glass was never drunk.
    func restoreDrinkAndReschedule(previous: TimeInterval?, defaults: UserDefaults = .standard, now: Date = .now) async {
        if let previous {
            defaults.set(previous, forKey: Self.lastDrinkKey)
        } else {
            defaults.removeObject(forKey: Self.lastDrinkKey)
        }
        await reschedule(defaults: defaults, now: now)
    }

    private func reschedule(defaults: UserDefaults, now: Date) async {
        let enabled = defaults.bool(forKey: PreferenceKeys.hydrationEnabled)
            && defaults.bool(forKey: PreferenceKeys.hydrationRemindersEnabled)
        guard enabled else { return }
        // `UserDefaults` is safe to read from any thread; it is only not
        // declared so.
        let stored = UncheckedSendableBox(defaults)
        await replace(at: now) {
            let defaults = stored.value
            let startRaw = defaults.object(forKey: PreferenceKeys.hydrationWindowStart) as? Int ?? 9 * 60
            let endRaw = defaults.object(forKey: PreferenceKeys.hydrationWindowEnd) as? Int ?? 21 * 60
            let interval = defaults.object(forKey: PreferenceKeys.hydrationIntervalMinutes) as? Int ?? 120
            return HydrationReminderPlan.make(
                start: TimeOfDay(rawMinutes: startRaw),
                end: TimeOfDay(rawMinutes: endRaw),
                intervalMinutes: interval,
                lastDrink: Self.lastDrinkToday(defaults: defaults, now: now),
                now: TimeOfDay(date: now)
            )
        }
    }
}
