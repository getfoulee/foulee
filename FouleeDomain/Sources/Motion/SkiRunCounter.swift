import Foundation

/// The runs down the slope of a day on skis or a board (#755), counted from
/// the climb and descent the barometer adds up.
///
/// A run is a descent of at least `minimumRunDescent`; the lift back up is a
/// climb of at least `minimumLiftAscent`, which ends the run and arms the
/// next one. Both thresholds are well above the barometer's own 3 m step
/// (`ElevationAccumulator`), so the bumps of a run — a few metres up over a
/// roller — never split it in two, and a short flat or uphill stretch on the
/// piste never counts a lift. A run counts once its descent reaches the
/// threshold, not when it ends: the screen says « 3 descentes » during the
/// third.
nonisolated public struct SkiRunCounter: Equatable, Sendable {
    /// A run shorter than this is a traverse or a drop to the lift: 30 m.
    public static let minimumRunDescent: Double = 30
    /// A climb shorter than this is a bump, not a lift: 30 m.
    public static let minimumLiftAscent: Double = 30
    /// Descent past this makes any climb before it a bump: 10 m.
    static let bumpForgiveness: Double = 10

    public private(set) var runs = 0
    private var last = Elevation.zero
    private var runDescent: Double = 0
    private var liftAscent: Double = 0
    private var isCounted = false

    public init() {}

    /// Hear the outing's cumulative climb and descent; they only grow.
    public mutating func record(_ total: Elevation) {
        let ascent = max(0, total.ascent - last.ascent)
        let descent = max(0, total.descent - last.descent)
        last = total
        if descent > 0 {
            runDescent += descent
            if runDescent >= Self.bumpForgiveness { liftAscent = 0 }
            if !isCounted, runDescent >= Self.minimumRunDescent {
                runs += 1
                isCounted = true
            }
        }
        if ascent > 0 {
            liftAscent += ascent
            if liftAscent >= Self.minimumLiftAscent {
                runDescent = 0
                isCounted = false
            }
        }
    }
}
