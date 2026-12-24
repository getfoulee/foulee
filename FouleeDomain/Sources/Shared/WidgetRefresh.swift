import Foundation

/// Picks the next timeline-refresh date so the daily WidgetKit budget
/// (~40-70 reloads/day, system-imposed) is spent where it matters: tight during
/// waking hours, asleep overnight.
///
/// During the active window the next refresh lands on a rounded N-minute
/// boundary (08:00, 08:20, …) rather than `now + N`, so the iPhone widgets and
/// the Watch complications — which refresh at different instants — converge on
/// the *same* wall-clock slots and appear to move together. Outside the window
/// a single wake is requested at the next window start, so none of the budget
/// is burnt overnight when nobody is looking.
nonisolated public enum WidgetRefresh {
    /// Daytime cadence in minutes: 36 reloads between 08:00 and 20:00, under
    /// the ~40 a day WidgetKit grants with room for the reloads a glass of
    /// water or a session asks for (#787). Ten minutes made 72, and the
    /// widgets froze in the evening once the budget ran out.
    public static let daytimeStepMinutes = 20
    public static let windowStartHour = 8
    public static let windowEndHour = 20

    /// Relevance score for a timeline entry: high inside the daytime window,
    /// so the Smart Stack surfaces the widget while its figures are re-read.
    public static func relevanceScore(at date: Date, calendar: Calendar = .current) -> Float {
        let hour = calendar.component(.hour, from: date)
        return hour >= windowStartHour && hour < windowEndHour ? 1 : 0.2
    }

    /// The next local midnight strictly after `now`. Providers date a second,
    /// zeroed timeline entry here so daily counters reset at 00:00 via the
    /// pre-rendered timeline — no reload (and no budget) needed overnight.
    public static func nextMidnight(after now: Date, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(1, daysFrom: now)
    }

    public static func nextRefresh(after now: Date, calendar: Calendar = .current) -> Date {
        let hour = calendar.component(.hour, from: now)
        if hour >= windowStartHour, hour < windowEndHour {
            return nextDaytimeSlot(after: now, calendar: calendar)
        }
        return nextWindowStart(after: now, hour: hour, calendar: calendar)
    }

    /// The next rounded multiple of `daytimeStepMinutes` strictly after `now`.
    private static func nextDaytimeSlot(after now: Date, calendar: Calendar) -> Date {
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        let target = (minute / daytimeStepMinutes + 1) * daytimeStepMinutes
        let topOfHour = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) ?? now
        // `target` can be 60 (e.g. at :55) — adding minutes rolls into the next
        // hour, which is exactly what we want.
        return calendar.date(byAdding: .minute, value: target, to: topOfHour)
            ?? now.addingTimeInterval(TimeInterval(daytimeStepMinutes * 60))
    }

    /// `windowStartHour` today if we're before it, otherwise tomorrow.
    private static func nextWindowStart(after now: Date, hour: Int, calendar: Calendar) -> Date {
        let startOfDay = calendar.startOfDay(for: now)
        let todayStart = calendar.date(byAdding: .hour, value: windowStartHour, to: startOfDay) ?? now
        if hour < windowStartHour { return todayStart }
        return calendar.date(byAdding: .day, value: 1, to: todayStart)
            ?? now.addingTimeInterval(8 * 60 * 60)
    }
}
