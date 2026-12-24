import Foundation

/// Something a session says aloud as it happens (#1051, #1143): a kilometre
/// crossed, the pause and the resume, a new interval step.
nonisolated public enum SessionCue: Equatable, Sendable {
    case kilometre(KilometreSplit)
    case paused
    case resumed
    case intervalStep(IntervalStep)

    /// The words, the same on the iPhone and on the watch.
    public func spoken(locale: Locale = .app) -> String {
        switch self {
        case .kilometre(let split): split.announcement
        case .paused: SpokenCue.paused(locale: locale)
        case .resumed: SpokenCue.resumed(locale: locale)
        case .intervalStep(let step): step.announcement(locale: locale)
        }
    }
}

/// Which cues a change of the session calls for: decided here from two
/// readings of the session, played by the device that holds it.
nonisolated public enum SessionCues {
    /// What of a session its cues depend on, at one instant.
    public struct Moment: Equatable, Sendable {
        /// The kilometres announced so far, the last one first to be told.
        public var lastKilometre: KilometreSplit?
        public var isPaused: Bool
        /// The outing is being saved or dropped: its end is not a pause.
        public var isEnding: Bool
        /// The interval step under way and its rank; `nil` without a plan.
        public var intervalStepIndex: Int?
        public var intervalStep: IntervalStep?

        public init(
            lastKilometre: KilometreSplit?,
            isPaused: Bool,
            isEnding: Bool = false,
            intervalStepIndex: Int? = nil,
            intervalStep: IntervalStep? = nil
        ) {
            self.lastKilometre = lastKilometre
            self.isPaused = isPaused
            self.isEnding = isEnding
            self.intervalStepIndex = intervalStepIndex
            self.intervalStep = intervalStep
        }

        /// The moment of a watch session.
        public init(_ metrics: WatchWorkoutMetrics, isEnding: Bool) {
            self.init(
                lastKilometre: metrics.announcedSplits.last,
                isPaused: metrics.isPaused,
                isEnding: isEnding,
                intervalStepIndex: metrics.intervals?.stepIndex,
                intervalStep: metrics.intervals?.step
            )
        }
    }

    /// The cues of the change from `old` to `new`, in the order they are said.
    ///
    /// - A kilometre: the last one, when it changed. Several crossed in one
    ///   late reading tell only the last, the one just run.
    /// - An interval step: the one a new rank opens.
    /// - The pause and the resume, except while the outing ends.
    public static func cues(from old: Moment, to new: Moment) -> [SessionCue] {
        var cues: [SessionCue] = []
        if let split = kilometre(after: old.lastKilometre, now: new.lastKilometre) {
            cues.append(.kilometre(split))
        }
        if new.intervalStepIndex != old.intervalStepIndex, let step = new.intervalStep {
            cues.append(.intervalStep(step))
        }
        if new.isPaused != old.isPaused, !new.isEnding {
            cues.append(new.isPaused ? .paused : .resumed)
        }
        return cues
    }

    /// The kilometre to announce when the last one recorded went from
    /// `previous` to `latest`: `latest`, unless it is the same or none.
    public static func kilometre(after previous: KilometreSplit?, now latest: KilometreSplit?) -> KilometreSplit? {
        latest == previous ? nil : latest
    }
}
