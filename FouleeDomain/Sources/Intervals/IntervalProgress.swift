import Foundation

/// Where a session stands in its `IntervalPlan` (#879).
///
/// Driven by the session's own totals rather than by a clock: `elapsed` is
/// the active time the workout reports, which a pause stops, so a paused
/// session pauses its step too; `distance` is the session's distance in
/// metres. `Codable` so a session the watch relaunches resumes at its step.
nonisolated public struct IntervalProgress: Codable, Equatable, Sendable {
    /// What is left of the step under way.
    public enum Remaining: Equatable, Sendable {
        case time(TimeInterval)
        case distance(meters: Double)
        /// An open step: it ends on « Suivant ».
        case open
    }

    public let plan: IntervalPlan
    public private(set) var stepIndex: Int
    /// The session's active time and distance when the step under way began.
    public private(set) var stepStartElapsed: TimeInterval
    public private(set) var stepStartDistance: Double

    /// A plan starting at the session's current totals.
    public init(plan: IntervalPlan, elapsed: TimeInterval = 0, distance: Double = 0) {
        self.plan = plan
        stepIndex = 0
        stepStartElapsed = elapsed
        stepStartDistance = distance
    }

    /// The step under way, `nil` once the plan is done: the session then
    /// carries on as a free one.
    public var currentStep: IntervalStep? {
        let steps = plan.steps
        return steps.indices.contains(stepIndex) ? steps[stepIndex] : nil
    }

    public var isFinished: Bool {
        currentStep == nil
    }

    /// What is left of the step at these totals; `nil` once the plan is done.
    public func remaining(elapsed: TimeInterval, distance: Double) -> Remaining? {
        guard let step = currentStep else { return nil }
        switch step.goal {
        case .time(let seconds):
            return .time(max(0, seconds - (elapsed - stepStartElapsed)))
        case .distance(let meters):
            return .distance(meters: max(0, meters - (distance - stepStartDistance)))
        case .open:
            return .open
        }
    }

    /// Moves on when the step's goal is reached, the next step starting where
    /// the goal was met rather than where the watch noticed it. Steps a long
    /// gap overshot are skipped in turn. Returns the steps that began, so the
    /// watch buzzes for each new one.
    @discardableResult
    public mutating func advance(elapsed: TimeInterval, distance: Double) -> [IntervalStep] {
        var began: [IntervalStep] = []
        while let step = currentStep {
            switch step.goal {
            case .time(let seconds) where elapsed - stepStartElapsed >= seconds:
                moveOn(elapsed: stepStartElapsed + seconds, distance: distance)
            case .distance(let meters) where distance - stepStartDistance >= meters:
                moveOn(elapsed: elapsed, distance: stepStartDistance + meters)
            default:
                return began
            }
            if let next = currentStep { began.append(next) }
        }
        return began
    }

    /// « Suivant »: ends the step under way at these totals, whatever its
    /// goal. Returns the step that began, `nil` once the plan is done.
    @discardableResult
    public mutating func skip(elapsed: TimeInterval, distance: Double) -> IntervalStep? {
        guard !isFinished else { return nil }
        moveOn(elapsed: elapsed, distance: distance)
        return currentStep
    }

    private mutating func moveOn(elapsed: TimeInterval, distance: Double) {
        stepIndex += 1
        stepStartElapsed = elapsed
        stepStartDistance = distance
    }
}
