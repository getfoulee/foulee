import Foundation

/// How much of a goal's ring or track to fill (#1411). Only the fill is
/// bounded: 8 250 steps of 8 000 fill the track, and the screen still writes
/// 8 250.
nonisolated public enum GoalFill {
    /// `value` over `goal`, within `0...1`. A goal of zero or less fills
    /// nothing rather than dividing by it; `nil` when the value is unknown,
    /// so the screen can tell « nothing yet » from « zero ».
    public static func fraction(value: Int?, goal: Int) -> Double? {
        guard let value else { return nil }
        guard goal > 0 else { return 0 }
        return min(max(Double(value) / Double(goal), 0), 1)
    }
}
