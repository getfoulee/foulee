import Dependencies
import FouleeDomain
import Foundation

/// Computes the set of `OutingReminder`s implied by the current
/// `UserPreferences` and pushes them to `NotificationsClient`. Pure logic
/// helpers (`reminders(for:)`, `reminderTime(forWindowStart:)`) are
/// `static` so they can be unit-tested without spinning up the client.
struct OutingReminderScheduler {
    @Dependency(\.notifications) private var notifications
    @Dependency(\.reminderQueue) private var reminderQueue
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

    /// How many weeks a moved evening reminder is dated for. iOS has no
    /// weekly repeat that starts next week, so the day keeps its reminder
    /// that long without a sync; the next sync makes it weekly again.
    nonisolated static let movedWeeks = 4

    /// The evening reminders (#932), one weekly repeat per active day. Once
    /// today's goal is reached before the reminder's hour, today's becomes
    /// one-offs on the same weekday of the coming weeks: it never reaches
    /// someone who has already moved.
    nonisolated static func eveningReminders(
        days: Set<Weekday>,
        at time: TimeOfDay,
        goalReachedToday: Bool,
        now: Date,
        calendar: Calendar = .current
    ) -> [OutingReminder] {
        days.sorted(by: { $0.rawValue < $1.rawValue }).flatMap { day -> [OutingReminder] in
            let weekly = OutingReminder(weekday: day, time: time, kind: .evening)
            guard goalReachedToday, day.calendarWeekday == calendar.component(.weekday, from: now) else { return [weekly] }
            let moved = comingWeeks(skipping: time, now: now, calendar: calendar).map { date in
                var reminder = weekly
                reminder.onlyOn = date
                return reminder
            }
            return moved.isEmpty ? [weekly] : moved
        }
    }

    /// The same weekday of the `movedWeeks` coming weeks, or none when
    /// today's reminder has already gone: then the weekly repeat is the next
    /// one anyway.
    nonisolated static func comingWeeks(skipping time: TimeOfDay, now: Date, calendar: Calendar) -> [DateComponents] {
        guard TimeOfDay(date: now, calendar: calendar) < time else { return [] }
        return (1...movedWeeks)
            .compactMap { calendar.date(byAdding: .day, value: 7 * $0, to: now) }
            .map { calendar.dateComponents([.year, .month, .day], from: $0) }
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
    /// repeatedly: the requests are replaced only when the schedule or the
    /// permission changed since they were last (`ReminderQueue`).
    /// A denied authorization (or any scheduling hiccup) is absorbed, and
    /// tried again at the next sync; the Settings screen exposes the toggle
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
        let (notifications, now) = (notifications, date.now)
        await reminderQueue.replace(.outing, from: { @MainActor in
            let reached = goalReachedToday
                ?? Self.goalReached(in: SharedStore.read(), goal: preferences.minutesGoal, now: now)
            return ReminderInputs(
                authorization: await notifications.authorizationStatus(),
                outing: Self.reminders(for: preferences, goalReachedToday: reached, now: now)
            )
        }, with: { try await notifications.replaceOutingReminders($0.outing) })
    }

    /// Add a one-shot reminder in `interval` seconds (bell-menu "Plus tard"
    /// actions). Independent of the recurring weekly schedule.
    ///
    /// Returns when it will fire, which the home confirms, or `nil` when
    /// nothing was scheduled: iOS does not let Foulée notify, or it refused
    /// the request.
    @discardableResult
    func snooze(after interval: TimeInterval) async -> Date? {
        guard NotificationPermission(await notifications.authorizationStatus()) == .allowed,
              (try? await notifications.scheduleSnooze(interval)) != nil else { return nil }
        return date.now.addingTimeInterval(interval)
    }
}

/// A Health wake that finds today's goal reached moves today's evening
/// reminder to the coming weeks (#932), so it never reaches someone who has
/// already moved, even with the app closed all day. Once a day at most: the
/// hourly wakes would otherwise replace the same requests each time.
///
/// `nonisolated`: runs from the HealthKit background wakes, which read the
/// preferences straight from the defaults (`UserPreferences` is main-actor).
nonisolated enum EveningReminderSkip {
    private static let skippedDayKey = "reminders.eveningSkippedAt"

    /// The one-offs that replace today's evening reminder, or none when
    /// there is nothing to move: no evening reminder, a rest day, the goal
    /// not reached, or today's reminder already gone.
    static func reminders(
        minutes: Int,
        goal: Int,
        days: Set<Weekday>,
        time: TimeOfDay?,
        now: Date,
        calendar: Calendar = .current
    ) -> [OutingReminder] {
        guard let time, minutes >= goal else { return [] }
        let today = days.filter { $0.calendarWeekday == calendar.component(.weekday, from: now) }
        return OutingReminderScheduler
            .eveningReminders(days: today, at: time, goalReachedToday: true, now: now, calendar: calendar)
            .filter { $0.onlyOn != nil }
    }

    static func run(minutes: Int, now: Date, defaults: UserDefaults) async {
        @Dependency(\.notifications) var notifications
        @Dependency(\.reminderQueue) var reminderQueue
        let stamp = defaults.double(forKey: skippedDayKey)
        if stamp > 0, Calendar.current.isDate(Date(timeIntervalSince1970: stamp), inSameDayAs: now) { return }
        let preferences = BackgroundStreakRefresh.preferences(defaults: defaults)
        let moved = reminders(
            minutes: minutes,
            goal: preferences.goalMinutes,
            days: preferences.activeDays,
            time: UserPreferences.eveningReminderTime(ifOnIn: defaults),
            now: now
        )
        guard let weekday = moved.first?.weekday else { return }
        // In turn with the foreground's sync, which replaces the whole set.
        // Marked only once the requests are in: a refused add is retried on
        // the next wake.
        guard await reminderQueue.change(.outing, with: {
            try await notifications.replaceOutingRemindersOfWeekday(weekday, moved)
        }) else { return }
        defaults.set(now.timeIntervalSince1970, forKey: skippedDayKey)
    }
}
