import Foundation

/// A challenge scheduled for the streak (#756): one sport, a duration, a day
/// and a time. WorkoutKit puts it in the watch's Exercice app at that time;
/// Foulée writes no training engine of its own.
nonisolated public struct StreakChallenge: Equatable, Sendable {
    public var sport: SportID
    public var minutes: Int
    public var date: Date

    /// From 10 to 60 minutes, by 5.
    public static let minutesRange = 10...60
    public static let minutesStep = 5
    public static let defaultMinutes = 20

    public init(sport: SportID, minutes: Int = defaultMinutes, date: Date) {
        self.sport = sport
        self.minutes = minutes
        self.date = date
    }

    /// « Vélo · 20 min »: the name the Exercice app and the Bilan show.
    public var title: String {
        kitText("\(sport.descriptor.label) · \(minutes) min")
    }

    /// Whether it can still be scheduled: only in the future.
    public func isSchedulable(at now: Date) -> Bool { date > now }

    /// The minute it starts, as WorkoutKit takes it.
    public func dateComponents(calendar: Calendar) -> DateComponents {
        calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    /// The sports a challenge offers, favourites first: the watch's, but for
    /// a swim, whose pool WorkoutKit cannot ask for, and a triathlon, which is
    /// a plan of its own.
    public static func sports(favorites: Set<SportID>) -> [SportID] {
        let sections = SportChoice.sections(favorites: favorites, on: .watch)
        return (sections.favorites + sections.others)
            .map(\.sport)
            .filter { ![.swimming, .multisport].contains($0.descriptor.family) }
    }

    /// The time a new challenge proposes: the next whole hour at least an
    /// hour away, so there is time to get ready.
    public static func defaultDate(after now: Date, calendar: Calendar) -> Date {
        let inAnHour = now.addingTimeInterval(3_600)
        let hour = calendar.dateInterval(of: .hour, for: inAnHour)?.start ?? inAnHour
        return hour < inAnHour ? hour.addingTimeInterval(3_600) : hour
    }
}
