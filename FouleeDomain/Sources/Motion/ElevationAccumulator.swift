import Foundation

/// The climb and the descent of an outing, in metres (issue #564). Measured
/// apart and never added: 100 m up and 100 m down is a 100 m climb.
nonisolated public struct Elevation: Codable, Equatable, Sendable {
    public var ascent: Double
    public var descent: Double

    public static let zero = Elevation(ascent: 0, descent: 0)

    public init(ascent: Double, descent: Double) {
        self.ascent = ascent
        self.descent = descent
    }

    public static func + (lhs: Elevation, rhs: Elevation) -> Elevation {
        Elevation(ascent: lhs.ascent + rhs.ascent, descent: lhs.descent + rhs.descent)
    }

    public static func += (lhs: inout Elevation, rhs: Elevation) {
        lhs = lhs + rhs
    }

    /// « ↑ 120 m · ↓ 115 m », either half left out under a metre, or `nil`
    /// when neither was measured (issue #535): absent, not « ↑ 0 m ».
    public var text: String? {
        let parts = [
            ascent >= 1 ? "↑ \(Int(ascent.rounded()).groupedText()) m" : nil,
            descent >= 1 ? "↓ \(Int(descent.rounded()).groupedText()) m" : nil
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The same, as VoiceOver says it: « 120 mètres de montée, 115 mètres de
    /// descente ».
    public var spokenText: String? {
        let parts = [
            ascent >= 1 ? kitText("\(Int(ascent.rounded())) mètres de montée") : nil,
            descent >= 1 ? kitText("\(Int(descent.rounded())) mètres de descente") : nil
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

/// Turns a stream of (signed) relative-altitude readings into the climb and
/// the descent of an outing, the barometer's noise and drift left out (issues
/// #563, #1287). Pure + value type so it's trivially unit-testable. In the kit
/// since the watch measures the climb too (issue #535).
///
/// **A threshold, not every delta.** The barometer reads about once a second
/// and never stands still: tenths of a metre up, tenths down, all the time.
/// Summing every rise counted each of those, and an hour on the flat came out
/// at hundreds of metres climbed. A turn — up after down, or the first move —
/// only counts once the altitude has moved `threshold` away from the last top
/// or bottom — the way sports watches measure it — and then it counts whole,
/// and so does every metre onward in the same way until the next turn. A dip
/// shallower than the threshold is no descent, and a slope loses nothing but
/// a last stretch too short to be one.
///
/// **Smoothed before the threshold.** On the wrist the raw readings swing by
/// a metre or two each way — arm swing, wind, a running stride — and every
/// swing that reached the threshold counted whole, up then down: a 55 m loop
/// read 127 m up and 191 m down (#1287). The readings now go through a
/// low-pass first, an exponential average over `smoothing` seconds of the
/// readings' own timestamps. It leaves tenths of a metre of that noise and
/// delays a real slope by a few seconds, no more.
///
/// **Pulled towards the absolute altitude, slowly.** The barometer drifts
/// with the weather and the warmth of the wrist: the same loop ended 64 m
/// lower than it started, and every metre of that drift counted as descent.
/// Where the device gives one, Apple's absolute altitude is corrected by the
/// GPS: it does not drift, but it is noisy and corrects itself by steps. So
/// it never counts on its own: it only moves an offset added to the smoothed
/// relative altitude, over `driftCorrection` seconds (longer when its
/// accuracy is poor) — slow enough to average its noise, fast enough to
/// follow a drift of a metre a minute within a few metres. Its first reading,
/// and any jump of more than `referenceJump`, move the reference without
/// counting anything: a new GPS fix, not a slope.
nonisolated public struct ElevationAccumulator: Sendable {
    /// How far the smoothed altitude must move from the last point kept
    /// before the move counts. Well above what the smoothing leaves of the
    /// barometer's noise, below any slope a walker would call one: 3 m.
    public static let threshold: Double = 3
    /// The low-pass's time constant on the relative altitude: 15 s.
    static let smoothing: TimeInterval = 15
    /// The time constant that pulls the offset towards the absolute altitude,
    /// at `referenceAccuracy` or better: 2 min, so a drift of a metre a
    /// minute is followed within about 2 m.
    static let driftCorrection: TimeInterval = 120
    /// The accuracy at which the absolute altitude is trusted fully; worse,
    /// the pull slows in proportion: 10 m.
    static let referenceAccuracy: Double = 10
    /// An absolute reading less accurate than this is ignored: 30 m.
    static let worstAccuracy: Double = 30
    /// A gap between the absolute altitude and the offset past which the
    /// reference itself moved — a new fix: 25 m. A drift never builds up to
    /// that, since the offset follows it.
    static let referenceJump: Double = 25

    /// The relative altitude smoothed, and the time of its last reading.
    private var smoothed: (altitude: Double, time: TimeInterval)?
    /// The last raw relative altitude, which the absolute one is compared to.
    private var lastRelative: Double?
    /// What the absolute altitude says the relative one is off by, and the
    /// time of its last reading; `nil` until a usable absolute reading.
    private var offset: (value: Double, time: TimeInterval)?
    /// The last altitude a change was counted from, offset included: the top
    /// of a climb, the bottom of a descent.
    private var anchor: Double?
    /// Whether the last change counted was a climb; `nil` before the first.
    private var isClimbing: Bool?
    public private(set) var elevation = Elevation.zero

    public init() {}

    /// Feed the next barometer reading, `time` in seconds on any clock that
    /// only moves forward; returns the running climb and descent.
    public mutating func add(relativeAltitude: Double, at time: TimeInterval) -> Elevation {
        lastRelative = relativeAltitude
        if let smoothed {
            let elapsed = time - smoothed.time
            guard elapsed > 0 else { return elevation }
            let weight = 1 - exp(-elapsed / Self.smoothing)
            self.smoothed = (smoothed.altitude + weight * (relativeAltitude - smoothed.altitude), time)
        } else {
            smoothed = (relativeAltitude, time)
        }
        return counted()
    }

    /// Feed the next absolute altitude and its accuracy, both in metres, on
    /// the clock of `add(relativeAltitude:at:)`; returns the running climb and
    /// descent.
    public mutating func add(absoluteAltitude: Double, accuracy: Double, at time: TimeInterval) -> Elevation {
        guard let lastRelative, accuracy > 0, accuracy <= Self.worstAccuracy else { return elevation }
        let target = absoluteAltitude - lastRelative
        guard let offset, abs(target - offset.value) <= Self.referenceJump else {
            // A new reference: the anchor moves with it, nothing counts.
            anchor = anchor.map { $0 + target - (offset?.value ?? 0) }
            self.offset = (target, time)
            return elevation
        }
        let elapsed = time - offset.time
        guard elapsed > 0 else { return elevation }
        let span = Self.driftCorrection * max(1, accuracy / Self.referenceAccuracy)
        let weight = 1 - exp(-elapsed / span)
        self.offset = (offset.value + weight * (target - offset.value), time)
        return counted()
    }

    /// Counts the move of the smoothed, corrected altitude since the anchor:
    /// any move onward in the way it already goes, a turn once it reaches the
    /// threshold.
    private mutating func counted() -> Elevation {
        guard let smoothed else { return elevation }
        let altitude = smoothed.altitude + (offset?.value ?? 0)
        guard let anchor else {
            self.anchor = altitude
            return elevation
        }
        let delta = altitude - anchor
        let onward = isClimbing.map { $0 == (delta > 0) } ?? false
        guard onward || abs(delta) >= Self.threshold else { return elevation }
        if delta > 0 {
            elevation.ascent += delta
        } else {
            elevation.descent -= delta
        }
        isClimbing = delta > 0
        self.anchor = altitude
        return elevation
    }
}
