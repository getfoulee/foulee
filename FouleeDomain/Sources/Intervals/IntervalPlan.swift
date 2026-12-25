import Foundation

/// A session built of repetitions, as Garmin's « Intervalles » button builds
/// them (#879): an optional warm-up, an effort and a recovery repeated N
/// times, an optional cool-down.
///
/// Any sport can run one: a run (400 m fast, 1:30 easy), a strength circuit
/// (40 s on, 20 s off), a ride or a rower. A distance goal is only offered to
/// the sports that measure a distance (`isAllowed(for:)`).
nonisolated public struct IntervalPlan: Codable, Equatable, Hashable, Sendable {
    /// When a step ends.
    public enum Goal: Codable, Equatable, Hashable, Sendable {
        /// After this many seconds of activity (a pause stops the count).
        case time(TimeInterval)
        /// After this many metres.
        case distance(meters: Double)
        /// When the person presses « Suivant », as Garmin's lap button.
        case open
    }

    /// The format this build writes; routines (#883) store plans.
    public static let currentVersion = 1
    public static let repeatRange: ClosedRange<Int> = 1...99

    public var version: Int
    public var warmUp: Goal?
    public var work: Goal
    /// `nil`: the efforts follow each other without a recovery.
    public var recovery: Goal?
    public var repeats: Int
    public var coolDown: Goal?

    public init(warmUp: Goal? = nil, work: Goal, recovery: Goal?, repeats: Int, coolDown: Goal? = nil) {
        version = Self.currentVersion
        self.warmUp = warmUp
        self.work = work
        self.recovery = recovery
        self.repeats = min(max(repeats, Self.repeatRange.lowerBound), Self.repeatRange.upperBound)
        self.coolDown = coolDown
    }

    /// Whether this build knows the format the plan was written in: a plan a
    /// newer build wrote may mean something its known fields do not say.
    var isReadable: Bool {
        version <= Self.currentVersion
    }

    /// Whether `sport` can run this plan: a distance goal needs a sport that
    /// measures one.
    public func isAllowed(for sport: SportDescriptor) -> Bool {
        sport.capabilities.contains(.distance) || !goals.contains { $0.isDistance }
    }

    /// Every step in order. The recovery after the last effort is left out:
    /// the series is over, and the cool-down, if any, follows straight away.
    public var steps: [IntervalStep] {
        var steps: [IntervalStep] = []
        if let warmUp { steps.append(IntervalStep(kind: .warmUp, goal: warmUp, repetition: nil)) }
        for repetition in 1...repeats {
            steps.append(IntervalStep(kind: .work, goal: work, repetition: repetition))
            if let recovery, repetition < repeats {
                steps.append(IntervalStep(kind: .recovery, goal: recovery, repetition: repetition))
            }
        }
        if let coolDown { steps.append(IntervalStep(kind: .coolDown, goal: coolDown, repetition: nil)) }
        return steps
    }

    private var goals: [Goal] {
        [warmUp, work, recovery, coolDown].compactMap(\.self)
    }
}

/// One step of an `IntervalPlan`, flattened.
nonisolated public struct IntervalStep: Codable, Equatable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case warmUp
        case work
        case recovery
        case coolDown
    }

    public var kind: Kind
    public var goal: IntervalPlan.Goal
    /// The repetition an effort or a recovery belongs to, from 1; `nil` for
    /// the warm-up and the cool-down.
    public var repetition: Int?
}

nonisolated extension IntervalPlan.Goal {
    var isDistance: Bool {
        if case .distance = self { return true }
        return false
    }
}
