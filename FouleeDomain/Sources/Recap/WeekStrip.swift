import Foundation

/// The week on the home (#1415): Monday to Sunday, one state per day, and
/// « 4/7 jours tenus ». Built from the week so far, whose days are the ones
/// lived; the rest of the week comes from its period.
nonisolated public struct WeekStrip: Equatable, Sendable {
    /// How a day is drawn.
    nonisolated public enum State: Equatable, Sendable {
        /// An active day on which the minutes goal was reached, today included.
        case kept
        /// Today, its goal not reached yet.
        case today
        /// An active day gone by without the goal.
        case missed
        /// A rest day gone by: never counted as missed.
        case rest
        /// A day still to come.
        case upcoming
    }

    nonisolated public struct Day: Equatable, Sendable, Identifiable {
        public var date: Date
        public var state: State
        public var isToday: Bool

        public var id: Date { date }

        public init(date: Date, state: State, isToday: Bool) {
            self.date = date
            self.state = state
            self.isToday = isToday
        }
    }

    /// The seven days, Monday first.
    public var days: [Day]
    /// Active days of the week on which the goal held.
    public var keptDays: Int
    /// Active days of the whole week, those still to come included: the
    /// « 7 » of « 4/7 ».
    public var plannedDays: Int

    /// - Parameters:
    ///   - recap: the week so far, as the Bilan reads it.
    ///   - activeDays: the days the user moves on, for the days still to
    ///     come; empty means every day, as in `Recap`.
    ///   - paused: the days of a pause (#753), out of the count to come.
    ///   - now: what « today » is.
    public init(recap: Recap, activeDays: Set<Weekday>, paused: Set<Date> = [], now: Date, calendar: Calendar = .iso8601Monday) {
        let weekdays = activeDays.isEmpty ? Set(1...7) : activeDays.calendarWeekdays
        let lived = recap.days.map { day in
            let isToday = calendar.isDate(day.date, inSameDayAs: now)
            let reached = day.isPlanned && recap.goalMinutes > 0 && day.minutes >= recap.goalMinutes
            let state: State = if reached {
                .kept
            } else if isToday {
                .today
            } else {
                day.isPlanned ? .missed : .rest
            }
            return Day(date: day.date, state: state, isToday: isToday)
        }
        let toCome = recap.period.daysToCome(calendar: calendar)
        days = lived + toCome.map { Day(date: $0, state: .upcoming, isToday: false) }
        keptDays = lived.filter { $0.state == .kept }.count
        plannedDays = recap.days.filter(\.isPlanned).count
            + toCome.filter { weekdays.contains(calendar.component(.weekday, from: $0)) && !paused.contains($0) }.count
    }
}
