import Foundation

/// The hydration reminders to keep pending: which ones fire today, and which
/// ones fire on the following days.
///
/// Without a glass today, the grid repeats every day. A glass moves today's
/// reminders (the next one a full interval after it) and today only: the
/// following days start again from the beginning of the window, whether the
/// app is opened or not. iOS has no repeat that starts tomorrow, so a slot
/// that must stay silent today repeats weekly on the six other weekdays, or
/// is dated day by day when that many requests do not fit.
nonisolated public struct HydrationReminderPlan: Equatable, Sendable {
    nonisolated public enum Recurrence: Hashable, Sendable {
        /// Every day, today included when the hour is still to come.
        case daily
        /// Every week, on the weekday that many days after today.
        case weekly(daysFromToday: Int)
        /// Once, that many days after today (0 is today).
        case once(daysFromToday: Int)
    }

    nonisolated public struct Request: Hashable, Sendable {
        public var time: TimeOfDay
        public var recurrence: Recurrence

        public init(time: TimeOfDay, recurrence: Recurrence) {
            self.time = time
            self.recurrence = recurrence
        }
    }

    public var requests: [Request]

    public init(requests: [Request] = []) {
        self.requests = requests
    }

    /// The most requests the water may keep pending. iOS keeps 64 for the
    /// whole app and drops the rest without a word; the outing, recap and
    /// session notifications need their share.
    public static let budget = 48

    /// Times from `start` to `end` (inclusive) every `intervalMinutes`.
    /// Empty when the window is degenerate or the interval is non-positive.
    public static func grid(start: TimeOfDay, end: TimeOfDay, intervalMinutes: Int) -> [TimeOfDay] {
        guard intervalMinutes > 0, end.rawMinutes >= start.rawMinutes else { return [] }
        return stride(from: start.rawMinutes, through: end.rawMinutes, by: intervalMinutes)
            .map(TimeOfDay.init(rawMinutes:))
    }

    /// The plan at `now`, `lastDrink` being today's last glass if any.
    ///
    /// A glass that constrains the day shifts today's grid: the next reminder
    /// a full interval after it, then every interval until `end`. When the
    /// shifted plan does not fit in `budget` (a short interval), today keeps
    /// the grid's own hours and only skips the ones less than an interval
    /// after the glass. A grid longer than `budget` loses its last hours.
    public static func make(
        start: TimeOfDay,
        end: TimeOfDay,
        intervalMinutes: Int,
        lastDrink: TimeOfDay?,
        now: TimeOfDay,
        budget: Int = budget
    ) -> HydrationReminderPlan {
        let standard = Array(grid(start: start, end: end, intervalMinutes: intervalMinutes).prefix(budget))
        let everyDay = HydrationReminderPlan(requests: standard.map { Request(time: $0, recurrence: .daily) })
        guard let lastDrink, intervalMinutes > 0 else { return everyDay }
        let anchor = lastDrink.rawMinutes + intervalMinutes
        guard anchor > start.rawMinutes else { return everyDay }
        let shifted = stride(from: anchor, through: end.rawMinutes, by: intervalMinutes)
            .map(TimeOfDay.init(rawMinutes:))
        let unshifted = standard.filter { $0.rawMinutes >= anchor }
        return plan(standard: standard, today: shifted, now: now, budget: budget)
            ?? plan(standard: standard, today: unshifted, now: now, budget: budget)
            ?? everyDay
    }

    /// `today`'s hours still to come today, and `standard` from tomorrow on;
    /// `nil` when that takes more than `budget` requests.
    private static func plan(
        standard: [TimeOfDay],
        today: [TimeOfDay],
        now: TimeOfDay,
        budget: Int
    ) -> HydrationReminderPlan? {
        let toCome = today.filter { $0 > now }
        // A daily repeat set now first fires today when its hour is still to
        // come, tomorrow otherwise: right for the hours already gone and for
        // the ones today keeps.
        let daily = standard.filter { $0 <= now || toCome.contains($0) }
        let todayOnly = toCome.filter { !standard.contains($0) }
        let fromTomorrow = standard.filter { $0 > now && !toCome.contains($0) }

        var requests = daily.map { Request(time: $0, recurrence: .daily) }
            + todayOnly.map { Request(time: $0, recurrence: .once(daysFromToday: 0)) }
        let room = budget - requests.count
        guard room >= 0 else { return nil }
        guard !fromTomorrow.isEmpty else { return HydrationReminderPlan(requests: requests) }

        if fromTomorrow.count * 6 <= room {
            requests += fromTomorrow.flatMap { time in
                (1...6).map { Request(time: time, recurrence: .weekly(daysFromToday: $0)) }
            }
        } else {
            let days = room / fromTomorrow.count
            guard days >= 1 else { return nil }
            requests += fromTomorrow.flatMap { time in
                (1...days).map { Request(time: time, recurrence: .once(daysFromToday: $0)) }
            }
        }
        return HydrationReminderPlan(requests: requests)
    }
}

nonisolated public extension HydrationReminderPlan.Request {
    /// Whether the request's trigger repeats.
    var repeats: Bool {
        switch recurrence {
        case .daily, .weekly: true
        case .once: false
        }
    }

    /// What the request's calendar trigger matches, `today` being the day the
    /// plan was made on.
    func dateComponents(today: Date, calendar: Calendar = .current) -> DateComponents {
        var components: DateComponents
        switch recurrence {
        case .daily:
            components = DateComponents()
        case .weekly(let days):
            let day = calendar.date(byAdding: .day, value: days, to: today) ?? today
            components = DateComponents(weekday: calendar.component(.weekday, from: day))
        case .once(let days):
            let day = calendar.date(byAdding: .day, value: days, to: today) ?? today
            components = calendar.dateComponents([.year, .month, .day], from: day)
        }
        components.hour = time.hour
        components.minute = time.minute
        return components
    }

    /// One identifier per request of a plan, under
    /// `HydrationNotification.reminderPrefix` so a new plan removes them all.
    var identifier: String {
        let slot = "\(HydrationNotification.reminderPrefix)\(time.rawMinutes)"
        switch recurrence {
        case .daily: return slot
        case .weekly(let days): return "\(slot).weekly.\(days)"
        case .once(let days): return "\(slot).once.\(days)"
        }
    }
}
