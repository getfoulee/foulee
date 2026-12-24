import Foundation

/// The sequence every widget of daily counters publishes: today's values from
/// `now`, the zeroed values from local midnight, and the date of the next
/// reload. The system swaps to the midnight slot without a reload, so no
/// widget shows yesterday's totals overnight. A provider maps `slots` to its
/// entries and never dates the reset itself.
nonisolated public struct CountersTimeline<Value: Sendable>: Sendable {
    nonisolated public struct Slot: Sendable {
        public let date: Date
        public let value: Value
        /// When the value was read: `now` before midnight, midnight from then
        /// on, since a zeroed day needs no read.
        public let fetchedAt: Date
    }

    /// In date order. The first is dated `now`; one is always dated the next
    /// local midnight and carries the reset value, like every slot after it.
    public let slots: [Slot]
    /// The reload policy's date (`WidgetRefresh.nextRefresh`).
    public let reloadAt: Date

    /// `today` until midnight, `reset` from midnight. With `spacing`, both are
    /// repeated every `spacing` seconds until the reload, for a view that
    /// counts down from its entry's date.
    public static func make(
        now: Date,
        today: Value,
        reset: Value,
        every spacing: TimeInterval? = nil,
        calendar: Calendar = .current
    ) -> CountersTimeline {
        let reloadAt = WidgetRefresh.nextRefresh(after: now, calendar: calendar)
        let midnight = WidgetRefresh.nextMidnight(after: now, calendar: calendar)
        var dates = [now]
        if let spacing, spacing > 0 {
            dates += stride(from: now.addingTimeInterval(spacing), to: min(reloadAt, midnight), by: spacing)
        }
        return assembled(
            today: dates.map { ($0, today) }, fetchedAt: now,
            reset: reset, midnight: midnight, every: spacing, reloadAt: reloadAt
        )
    }

    private static func assembled(
        today: [(date: Date, value: Value)],
        fetchedAt: Date,
        reset: Value,
        midnight: Date,
        every spacing: TimeInterval? = nil,
        reloadAt: Date
    ) -> CountersTimeline {
        var resetDates = [midnight]
        if let spacing, spacing > 0 {
            resetDates += stride(from: midnight.addingTimeInterval(spacing), to: reloadAt, by: spacing)
        }
        return CountersTimeline(
            slots: today.map { Slot(date: $0.date, value: $0.value, fetchedAt: fetchedAt) }
                + resetDates.map { Slot(date: $0, value: reset, fetchedAt: midnight) },
            reloadAt: reloadAt
        )
    }
}

nonisolated public extension CountersTimeline where Value == WidgetSnapshot {
    /// The snapshot until midnight, then the same snapshot with its day's
    /// counters zeroed (`zeroedIfStale`): goals, streak and settings stay.
    /// A snapshot stamped before `now`'s day is zeroed from the first slot.
    static func make(
        now: Date,
        snapshot: WidgetSnapshot,
        every spacing: TimeInterval? = nil,
        calendar: Calendar = .current
    ) -> CountersTimeline {
        let midnight = WidgetRefresh.nextMidnight(after: now, calendar: calendar)
        return make(
            now: now,
            today: snapshot.zeroedIfStale(today: calendar.startOfDay(for: now)),
            reset: snapshot.zeroedIfStale(today: midnight),
            every: spacing, calendar: calendar
        )
    }
}

nonisolated public extension CountersTimeline where Value == WidgetProjectedValue {
    /// The counters as read, their projection until the reload
    /// (`WidgetTimelineBuilder`), then zeros at midnight.
    static func make(now: Date, projecting counters: WidgetCounters, calendar: Calendar = .current) -> CountersTimeline {
        let reloadAt = WidgetRefresh.nextRefresh(after: now, calendar: calendar)
        let midnight = WidgetRefresh.nextMidnight(after: now, calendar: calendar)
        let values = WidgetTimelineBuilder.projectedValues(
            counters: counters, now: now, nextRefresh: reloadAt, nextMidnight: midnight, calendar: calendar
        )
        return assembled(
            today: values.map { ($0.date, $0) }, fetchedAt: now,
            reset: WidgetProjectedValue(date: midnight, steps: 0, minutes: 0, distanceKm: 0, calories: 0),
            midnight: midnight, reloadAt: reloadAt
        )
    }
}
