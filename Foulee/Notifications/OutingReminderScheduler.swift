import Dependencies
import FouleeDomain
import Foundation

/// Computes the set of `OutingReminder`s implied by the current
/// `UserPreferences` and pushes them to `NotificationsClient`. Pure logic
/// helpers (`reminders(for:)`, `reminderTime(forWindowStart:)`) are
/// `static` so they can be unit-tested without spinning up the client.
struct OutingReminderScheduler {
    @Dependency(\.notifications) private var notifications
    @Dependency(\.date) private var date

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
    /// With a time slot, 10 min before it. Without one (#932), in the evening,
    /// and today's moves to next week once today's goal is reached.
    static func reminders(
        for preferences: UserPreferences,
        goalReachedToday: Bool = false,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [OutingReminder] {
        guard preferences.notificationsEnabled else { return [] }
        guard let slot = preferences.timeSlot else {
            return eveningReminders(
                days: preferences.activeDays,
                at: preferences.eveningReminderTime,
                goalReachedToday: goalReachedToday,
                now: now,
                calendar: calendar
            )
        }
        let time = reminderTime(forWindowStart: slot.lowerBound)
        return preferences.activeDays
            .sorted(by: { $0.rawValue < $1.rawValue })
            .map { day in
                OutingReminder(weekday: day, time: time)
            }
    }

    /// The evening reminders (#932), one weekly repeat per active day. Once
    /// today's goal is reached before the reminder's hour, today's becomes a
    /// one-off on the same weekday next week: it never reaches someone who has
    /// already moved, and the next sync makes it weekly again.
    nonisolated static func eveningReminders(
        days: Set<Weekday>,
        at time: TimeOfDay,
        goalReachedToday: Bool,
        now: Date,
        calendar: Calendar = .current
    ) -> [OutingReminder] {
        days.sorted(by: { $0.rawValue < $1.rawValue }).map { day in
            var reminder = OutingReminder(weekday: day, time: time, kind: .evening)
            if goalReachedToday, day.calendarWeekday == calendar.component(.weekday, from: now) {
                reminder.onlyOn = nextWeek(skipping: time, now: now, calendar: calendar)
            }
            return reminder
        }
    }

    /// The same weekday next week, or `nil` when today's reminder has already
    /// gone: then the weekly repeat is the next one anyway.
    nonisolated static func nextWeek(skipping time: TimeOfDay, now: Date, calendar: Calendar) -> DateComponents? {
        guard TimeOfDay(date: now, calendar: calendar) < time,
              let day = calendar.date(byAdding: .day, value: 7, to: now)
        else { return nil }
        return calendar.dateComponents([.year, .month, .day], from: day)
    }

    /// Whether the shared snapshot says today's goal is reached — what the
    /// foreground sync knows before `TodayStore` has refreshed.
    nonisolated static func goalReached(
        in snapshot: WidgetSnapshot?,
        goal: Int,
        now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard let snapshot, let day = snapshot.day, calendar.isDate(day, inSameDayAs: now) else { return false }
        return snapshot.minutes >= goal
    }

    /// Push the current preferences' implied schedule to iOS. Safe to call
    /// repeatedly — the client replaces the previous Foulée requests.
    /// Single error boundary: a denied authorization (or any scheduling
    /// hiccup) is absorbed here; the Settings screen exposes the toggle
    /// the user would actually use to recover.
    ///
    /// `goalReachedToday` comes from `TodayStore` when it knows; else the
    /// shared snapshot decides.
    func sync(with preferences: UserPreferences, goalReachedToday: Bool? = nil) async {
        // Ensure notification permission when reminders are on (idempotent —
        // no re-prompt once the user has decided).
        // Not before the first session, though (#757).
        if preferences.notificationsEnabled, NotificationPromptGate.isOpen(preferences.defaults) {
            _ = try? await notifications.requestAuthorization()
        }
        let now = date.now
        let reached = goalReachedToday
            ?? Self.goalReached(in: SharedStore.read(), goal: preferences.minutesGoal, now: now)
        let reminders = Self.reminders(for: preferences, goalReachedToday: reached, now: now)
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

/// A Health wake that finds today's goal reached moves today's evening
/// reminder to next week (#932), so it never reaches someone who has already
/// moved — even with the app closed all day. Once a day at most: the hourly
/// wakes would otherwise re-add the same request each time.
///
/// `nonisolated`: runs from the HealthKit background wakes, which read the
/// preferences straight from the defaults (`UserPreferences` is main-actor).
nonisolated enum EveningReminderSkip {
    private static let skippedDayKey = "reminders.eveningSkippedAt"

    /// The one-off that replaces today's evening reminder, or `nil` when
    /// there is nothing to move: no evening reminder, a rest day, the goal
    /// not reached, or today's reminder already gone.
    static func reminder(
        minutes: Int,
        goal: Int,
        days: Set<Weekday>,
        time: TimeOfDay?,
        now: Date,
        calendar: Calendar = .current
    ) -> OutingReminder? {
        guard let time, minutes >= goal else { return nil }
        let today = days.filter { $0.calendarWeekday == calendar.component(.weekday, from: now) }
        return OutingReminderScheduler
            .eveningReminders(days: today, at: time, goalReachedToday: true, now: now, calendar: calendar)
            .first { $0.onlyOn != nil }
    }

    static func run(minutes: Int, now: Date, defaults: UserDefaults) async {
        @Dependency(\.notifications) var notifications
        let stamp = defaults.double(forKey: skippedDayKey)
        if stamp > 0, Calendar.current.isDate(Date(timeIntervalSince1970: stamp), inSameDayAs: now) { return }
        let preferences = BackgroundStreakRefresh.preferences(defaults: defaults)
        guard let reminder = reminder(
            minutes: minutes,
            goal: preferences.goalMinutes,
            days: preferences.activeDays,
            time: UserPreferences.eveningReminderTime(ifOnIn: defaults),
            now: now
        ) else { return }
        // Marked only once the request is in: a refused add is retried on the
        // next wake.
        guard (try? await notifications.scheduleOutingReminder(reminder)) != nil else { return }
        defaults.set(now.timeIntervalSince1970, forKey: skippedDayKey)
    }
}
