import Foundation

/// A day of the calendar, with no hour and no time zone: a pause taken in
/// Paris covers the same days in Tokyo.
nonisolated public struct CalendarDay: Hashable, Comparable, Sendable {
    private let year: Int
    private let month: Int
    private let day: Int

    /// The day `date` falls in where `calendar` is.
    public init(_ date: Date, calendar: Calendar = .current) {
        let parts = Self.gregorian(in: calendar).dateComponents([.year, .month, .day], from: date)
        (year, month, day) = (parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Reads « 2026-12-28 », and nothing else.
    public init?(text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.count) == [4, 2, 2] else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == 3 else { return nil }
        (year, month, day) = (numbers[0], numbers[1], numbers[2])
        // The 31st of February, or a sign among the digits.
        guard self.text == text, CalendarDay(start(in: .iso8601Monday), calendar: .iso8601Monday) == self else { return nil }
    }

    /// « 2026-12-28 », as it is stored.
    public var text: String {
        [(year, 4), (month, 2), (day, 2)]
            .map { number, width in String(repeating: "0", count: max(width - "\(number)".count, 0)) + "\(number)" }
            .joined(separator: "-")
    }

    /// The day's first instant in `calendar`, the key every history uses.
    public func start(in calendar: Calendar = .current) -> Date {
        let date = Self.gregorian(in: calendar).date(from: DateComponents(year: year, month: month, day: day, hour: 12))
        return calendar.startOfDay(for: date ?? .distantPast)
    }

    public func adding(_ days: Int) -> CalendarDay {
        let calendar = Calendar.iso8601Monday
        return CalendarDay(calendar.startOfDay(days, daysFrom: start(in: calendar)), calendar: calendar)
    }

    public static func < (one: CalendarDay, other: CalendarDay) -> Bool {
        (one.year, one.month, one.day) < (other.year, other.month, other.day)
    }

    /// The iPhone may count in another calendar; the stored days do not.
    private static func gregorian(in calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }
}

/// Days the user steps back from their goal (#753): sick, away, or none of
/// anyone's business. The streak neither grows nor breaks on them, as on a
/// rest day.
///
/// The first day the goal is reached ends the pause (`settled`): moving again
/// is all there is to do. No stock, no quota.
nonisolated public struct StreakPause: Hashable, Sendable {
    /// How long a pause asked « until I'm back » runs when no goal ends it.
    public static let maximumDays = 30

    /// How long the user asks for.
    nonisolated public enum Length: CaseIterable, Sendable {
        case today
        case threeDays
        case week
        case untilReturn

        var days: Int {
            switch self {
            case .today: 1
            case .threeDays: 3
            case .week: 7
            case .untilReturn: StreakPause.maximumDays
            }
        }
    }

    public let firstDay: CalendarDay
    /// Its last day, included.
    public let lastDay: CalendarDay
    /// Whether its last day is final. The goal ends a pause that is not over;
    /// one that is stays as it was lived, even if the goal changes later.
    public let isOver: Bool

    /// `nil` when it ends before it starts. Never longer than `maximumDays`.
    public init?(from firstDay: CalendarDay, through lastDay: CalendarDay, isOver: Bool = false) {
        guard firstDay <= lastDay else { return nil }
        self.firstDay = firstDay
        self.lastDay = min(lastDay, firstDay.adding(Self.maximumDays - 1))
        self.isOver = isOver
    }

    /// The pause asked for at `now`: from today, or from tomorrow when
    /// today's goal is already reached.
    public init(_ length: Length, at now: Date, isGoalMet: Bool, calendar: Calendar = .current) {
        firstDay = CalendarDay(now, calendar: calendar).adding(isGoalMet ? 1 : 0)
        lastDay = firstDay.adding(length.days - 1)
        isOver = false
    }

    /// Whether `date` is one of its days.
    public func covers(_ date: Date, calendar: Calendar = .current) -> Bool {
        (firstDay...lastDay).contains(CalendarDay(date, calendar: calendar))
    }

    /// Asked « until I'm back »: only the user's return is worth naming.
    public var isOpenEnded: Bool { lastDay == firstDay.adding(Self.maximumDays - 1) }

    /// « 2026-12-28/2027-01-03 », with « /over » once it is.
    public var text: String { "\(firstDay.text)/\(lastDay.text)" + (isOver ? Self.overSuffix : "") }

    public init?(text: String) {
        let isOver = text.hasSuffix(Self.overSuffix)
        let days = text.dropLast(isOver ? Self.overSuffix.count : 0).split(separator: "/", omittingEmptySubsequences: false)
        guard days.count == 2,
              let first = CalendarDay(text: String(days[0])), let last = CalendarDay(text: String(days[1])) else { return nil }
        self.init(from: first, through: last, isOver: isOver)
    }

    private static let overSuffix = "/over"
}

/// As its text, for the widgets' snapshot and the watch's payload.
nonisolated extension StreakPause: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let pause = StreakPause(text: try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "not a pause")
        }
        self = pause
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}

nonisolated public extension [StreakPause] {
    /// The pauses as `history` leaves them: the first day the goal is reached
    /// ends the one it falls in, the day before being its last. Those older
    /// than any streak counted are dropped.
    func settled(history: [DailyMinutes], goalMinutes: Int, today: Date, calendar: Calendar = .current) -> [StreakPause] {
        let minutes = history.minutesByDay(calendar: calendar)
        let now = CalendarDay(today, calendar: calendar)
        let oldest = now.adding(-StreakCalculator.historyWindowDays)
        return compactMap { pause -> StreakPause? in
            guard pause.lastDay >= oldest else { return nil }
            guard !pause.isOver, pause.firstDay <= now else { return pause }
            var day = pause.firstDay
            while day <= Swift.min(pause.lastDay, now) {
                if (minutes[day.start(in: calendar)] ?? 0) >= goalMinutes {
                    return StreakPause(from: pause.firstDay, through: day.adding(-1), isOver: true)
                }
                day = day.adding(1)
            }
            return StreakPause(from: pause.firstDay, through: pause.lastDay, isOver: pause.lastDay < now)
        }
    }

    /// The pause under way at `now`, or about to start.
    func current(at now: Date, calendar: Calendar = .current) -> StreakPause? {
        let today = CalendarDay(now, calendar: calendar)
        return first { !$0.isOver && $0.lastDay >= today }
    }

    /// « Reprendre »: the pause under way ends yesterday, and one that had
    /// covered no other day is forgotten.
    func resumed(at now: Date, calendar: Calendar = .current) -> [StreakPause] {
        guard let current = current(at: now, calendar: calendar) else { return self }
        let yesterday = CalendarDay(now, calendar: calendar).adding(-1)
        return compactMap { $0 == current ? StreakPause(from: $0.firstDay, through: yesterday, isOver: true) : $0 }
    }

    /// Every day paused, as the starts of day `StreakCalculator` reads.
    func days(calendar: Calendar = .current) -> Set<Date> {
        reduce(into: []) { days, pause in
            var day = pause.firstDay
            while day <= pause.lastDay {
                days.insert(day.start(in: calendar))
                day = day.adding(1)
            }
        }
    }
}

/// A streak just broken, yesterday or the day before, that a pause declared
/// after the fact would mend (#753): what « Tu étais en pause ? » asks about.
nonisolated public struct StreakGap: Equatable, Sendable {
    /// The missed days as a pause already over.
    public let pause: StreakPause
    /// The streak once they are paused.
    public let mended: Int

    /// A lone day kept before the gap is not worth a question.
    static let shortestStreak = 2

    /// - Parameter answered: the last day the question was answered « no »
    ///   for: it is never asked twice.
    public static func recent(
        history: [DailyMinutes],
        goalMinutes: Int,
        activeDays: Set<Weekday>,
        paused: Set<Date> = [],
        answered: CalendarDay? = nil,
        today: Date,
        calendar: Calendar = .current
    ) -> StreakGap? {
        let minutes = history.minutesByDay(calendar: calendar)
        let missed = [-2, -1].map { CalendarDay(today, calendar: calendar).adding($0) }.filter { day in
            let start = day.start(in: calendar)
            return answered.map { day > $0 } ?? true
                && StreakCalculator.isActive(start, activeDays: activeDays, calendar: calendar)
                && !paused.contains(start)
                && (minutes[start] ?? 0) < goalMinutes
        }
        guard let first = missed.first, let last = missed.last,
              let pause = StreakPause(from: first, through: last, isOver: true) else { return nil }
        func streak(_ paused: Set<Date>) -> Int {
            StreakCalculator.current(
                history: history, goalMinutes: goalMinutes, activeDays: activeDays, paused: paused, today: today, calendar: calendar
            )
        }
        let mended = streak(paused.union([pause].days(calendar: calendar)))
        return mended - streak(paused) >= shortestStreak ? StreakGap(pause: pause, mended: mended) : nil
    }
}
