import Foundation

/// One of today's five counters, as a wake reads them from Santé.
nonisolated public enum DayCounter: CaseIterable, Sendable {
    case steps
    case minutes
    case distance
    case calories
    case water
}

/// What woke the iPhone to refresh the widgets' snapshot (#1585): a Santé
/// observer, the app refresh task, a snapshot from the Garmin watch. Several
/// arrive together (one Garmin sync delivers steps and workouts at once), so
/// they are a set, and one pass serves them all.
nonisolated public struct HealthWake: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// The hourly steps observer.
    public static let steps = HealthWake(rawValue: 1 << 0)
    /// The water observer: a glass logged anywhere.
    public static let water = HealthWake(rawValue: 1 << 1)
    /// The workouts observer: an outing that landed in Santé.
    public static let workouts = HealthWake(rawValue: 1 << 2)
    /// The app refresh task, between two deliveries.
    public static let refresh = HealthWake(rawValue: 1 << 3)
    /// A day snapshot from the Garmin watch, which writes nothing to Santé.
    public static let garmin = HealthWake(rawValue: 1 << 4)

    /// The Santé observers. They fire in the foreground too, where the home
    /// reads the day and publishes it: they then leave the snapshot alone.
    public static let observers: HealthWake = [.steps, .water, .workouts]

    /// How long a pass may take. An observer holds Santé's completion handler
    /// for the whole pass, and iOS throttles the deliveries of an app that
    /// keeps it too long.
    public static let deadline: Duration = .seconds(15)

    /// The wakes that refresh the snapshot: all of them in the background,
    /// and in the foreground only those the home does not hear of.
    public func refreshingSnapshot(inForeground: Bool) -> HealthWake {
        inForeground ? subtracting(.observers) : self
    }

    /// The counters these wakes can have moved, and no other: steps and a
    /// workout move the activity, a glass moves the water, the Garmin watch
    /// lifts the three counters it measures. The refresh task, which no
    /// sample caused, reads them all.
    public var counters: Set<DayCounter> {
        if contains(.refresh) { return Set(DayCounter.allCases) }
        var counters: Set<DayCounter> = []
        if !isDisjoint(with: [.steps, .workouts]) { counters.formUnion([.steps, .minutes, .distance, .calories]) }
        if contains(.garmin) { counters.formUnion([.steps, .minutes, .distance]) }
        if contains(.water) { counters.insert(.water) }
        return counters
    }
}
