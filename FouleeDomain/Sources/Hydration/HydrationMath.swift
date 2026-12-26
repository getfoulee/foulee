import Foundation

/// Pure hydration arithmetic — extracted so the card stays declarative and the
/// rounding rules are unit-tested.
///
/// nonisolated: also read by `RecapWater`, outside the main actor.
nonisolated public enum HydrationMath {
    /// Progress toward the goal, clamped to 0…1 — the screen's drop and the
    /// week's rings (issue #355).
    public static func progress(intakeML: Int, goalML: Int) -> Double {
        guard goalML > 0 else { return 0 }
        return min(Double(intakeML) / Double(goalML), 1)
    }

    public static func reachedGoal(intakeML: Int, goalML: Int) -> Bool {
        goalML > 0 && intakeML >= goalML
    }

    /// Most glasses the card draws in a row; past it each one stands for a
    /// larger share of the goal, so a 4 L goal never overflows the card.
    public static let maxGlasses = 10

    /// How full each glass of the card's row is, `0...1` each (issue #353):
    /// as many glasses as the goal holds, rounded up and at most `maxGlasses`,
    /// sharing the goal evenly; the last one drunk may be partly filled. Empty
    /// when there is no goal to draw.
    public static func glassFills(intakeML: Int, goalML: Int, glassML: Int) -> [Double] {
        guard goalML > 0, glassML > 0 else { return [] }
        let count = min(Int((Double(goalML) / Double(glassML)).rounded(.up)), maxGlasses)
        let share = Double(goalML) / Double(count)
        let filled = Double(intakeML) / share
        return (0..<count).map { min(max(filled - Double($0), 0), 1) }
    }

    /// The sizes Réglages offers for a glass: 50 ml to 500 ml.
    public static let glassRange = 50...500
    /// The sizes the stepper goes through in millilitres: every 50 ml, and
    /// 330 ml, a can.
    static let glassSizes = (Array(stride(from: 50, through: 500, by: 50)) + [330]).sorted()
    /// The same in US fluid ounces: 4 fl oz to 16 fl oz by 2, all inside
    /// `glassRange` once stored in millilitres.
    static let glassOunces = (range: 4...16, step: 2)

    /// The daily goals Réglages offers: 1 L to 4 L by 200 ml.
    public static let goalRange = 1_000...4_000
    static let goalStep = 200
    /// The same in US fluid ounces: 40 fl oz to 128 fl oz by 8, a cup, all
    /// inside `goalRange` once stored in millilitres.
    static let goalOunces = (range: 40...128, step: 8)

    /// The glass size one press away, or `nil` at the end of the range. A
    /// size set before the stepper (270 ml) lands on the next one offered, so
    /// the sizes stay the same eleven for everyone. In fluid ounces the
    /// presses land on whole ounces, stored as the millilitres that read back
    /// as them.
    public static func glassSize(after current: Int, increasing: Bool, units: UnitSystem = .current) -> Int? {
        switch units.volume {
        case .litres:
            let next = increasing
                ? glassSizes.first { $0 > current } ?? glassRange.upperBound
                : glassSizes.last { $0 < current } ?? glassRange.lowerBound
            return next == current ? nil : next
        case .fluidOunces:
            let ounces = VolumeUnit.fluidOunces(millilitres: current)
            let next = stepped(ounces, by: glassOunces.step, increasing: increasing)
            let clamped = min(max(next, glassOunces.range.lowerBound), glassOunces.range.upperBound)
            return clamped == ounces ? nil : VolumeUnit.millilitres(fluidOunces: clamped)
        }
    }

    /// The next multiple of `step` above `value`, or the one below it.
    private static func stepped(_ value: Int, by step: Int, increasing: Bool) -> Int {
        increasing ? (value / step + 1) * step : (value + step - 1) / step * step - step
    }

    /// What the goal's slider moves: the goal as it is entered, millilitres
    /// or whole fluid ounces, with its bounds and its step.
    public struct GoalScale: Equatable, Sendable {
        public let range: ClosedRange<Int>
        public let step: Int
        let volume: VolumeUnit

        /// The stored millilitres as the slider's figure.
        public func entered(millilitres: Int) -> Int {
            let value = switch volume {
            case .litres: millilitres
            case .fluidOunces: VolumeUnit.fluidOunces(millilitres: millilitres)
            }
            return min(max(value, range.lowerBound), range.upperBound)
        }

        /// The millilitres to store for the slider's figure: they read back
        /// as that figure.
        public func millilitres(entered: Int) -> Int {
            switch volume {
            case .litres: entered
            case .fluidOunces: VolumeUnit.millilitres(fluidOunces: entered)
            }
        }
    }

    /// The goal's scale in `units`.
    public static func goalScale(units: UnitSystem = .current) -> GoalScale {
        switch units.volume {
        case .litres: GoalScale(range: goalRange, step: goalStep, volume: .litres)
        case .fluidOunces: GoalScale(range: goalOunces.range, step: goalOunces.step, volume: .fluidOunces)
        }
    }
}
