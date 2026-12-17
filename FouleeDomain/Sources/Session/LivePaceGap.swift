import Foundation

/// Why the live pace (or speed) has no figure yet (#1311), so the screen says
/// so instead of a lone dash: still settling in the first minute, the GPS gone
/// quiet for a sport whose distance comes from it, or simply unknown.
nonisolated public enum LivePaceGap: Equatable, Sendable {
    /// The first minute: the estimator needs a few metres before it speaks.
    case computing
    /// The distance comes from the GPS and no fix has come lately.
    case weakGPS
    /// Standing still, or a distance the phone cannot judge.
    case unknown

    /// How long the pace may take to show before the screen stops saying
    /// « Calcul… ».
    static let warmUp: TimeInterval = 60
    /// No fix for this long and the GPS is called weak: the pace estimator
    /// gives up after the same silence.
    static let fixTimeout: TimeInterval = 20

    /// - Parameters:
    ///   - elapsed: the outing's elapsed time.
    ///   - sport: the sport under way; only one measured along the route
    ///     depends on the GPS for its pace.
    ///   - lastFixElapsed: the outing's elapsed time at its latest GPS fix,
    ///     `nil` before the first.
    public init(elapsed: TimeInterval, sport: SportDescriptor, lastFixElapsed: TimeInterval?) {
        guard elapsed >= Self.warmUp else {
            self = .computing
            return
        }
        guard sport.measuresDistanceAlongRoute else {
            self = .unknown
            return
        }
        let silence = lastFixElapsed.map { elapsed - $0 } ?? elapsed
        self = silence > Self.fixTimeout ? .weakGPS : .unknown
    }
}
