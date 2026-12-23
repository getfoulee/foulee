import Foundation
import Testing
@testable import FouleeDomain

/// Cover for #563 and #1287: the barometer's noise and drift are not a climb.
/// Readings come once a second, timed from zero, as `CMAltimeter` sends them.
@Suite("ElevationAccumulator")
struct ElevationAccumulatorTests {
    /// Feeds `readings` one a second, from a fresh accumulator.
    private func accumulated(_ readings: [Double]) -> ElevationAccumulator {
        var accumulator = ElevationAccumulator()
        for (second, reading) in readings.enumerated() {
            _ = accumulator.add(relativeAltitude: reading, at: TimeInterval(second))
        }
        return accumulator
    }

    /// Each level held for two minutes, long past the smoothing.
    private func held(_ levels: [Double]) -> [Double] {
        levels.flatMap { Array(repeating: $0, count: 120) }
    }

    /// The usual loop of #1287 over an hour, in metres at `second`: 5 min
    /// flat, 55 m up in 20 min, 5 min at the top, 55 m down in 20 min, 10 min
    /// flat.
    private func loop(at second: Int) -> Double {
        let minute = Double(second) / 60
        switch minute {
        case ..<5: return 0
        case ..<25: return 55 * (minute - 5) / 20
        case ..<30: return 55
        case ..<50: return 55 - 55 * (minute - 30) / 20
        default: return 0
        }
    }

    /// The loop as the wrist reads it: ±1.5 m of noise every second, and the
    /// barometer drifting by `drift` metres over the hour. With `absolute`,
    /// also the GPS-corrected altitude (the loop from 120 m, ±2 m, accurate
    /// to 5 m) each second.
    private func outing(drift: Double, absolute: Bool) -> Elevation {
        var noise = SeededNoise(seed: 1_287)
        var accumulator = ElevationAccumulator()
        for second in 0..<3_600 {
            let time = TimeInterval(second)
            let relative = loop(at: second) + drift * time / 3_600 + noise.next(within: 1.5)
            _ = accumulator.add(relativeAltitude: relative, at: time)
            if absolute {
                let altitude = 120 + loop(at: second) + noise.next(within: 2)
                _ = accumulator.add(absoluteAltitude: altitude, accuracy: 5, at: time)
            }
        }
        return accumulator.elevation
    }

    /// Each level is held long enough for the smoothing to settle on it.
    @Test("A climb counts once past the threshold, whole")
    func accumulatesGain() {
        // 0, then 2 (under the threshold), 5 (+5), 3 (-2: noise), 8 (+3 since 5).
        let accumulator = accumulated(held([0, 2, 5, 3, 8]))
        #expect(abs(accumulator.elevation.ascent - 8) < 0.01)
        #expect(accumulator.elevation.descent == 0)
    }

    @Test("A climb waits for the smoothing, a jump of one reading counts nothing")
    func smoothsBeforeCounting() {
        var accumulator = ElevationAccumulator()
        _ = accumulator.add(relativeAltitude: 0, at: 0)
        // A 5 m spike for a single second: a gust, a swing of the arm.
        #expect(accumulator.add(relativeAltitude: 5, at: 1) == .zero)
        #expect(accumulator.add(relativeAltitude: 0, at: 2) == .zero)
    }

    /// The outing of #563: an hour on the flat, the barometer wobbling by up
    /// to half a metre every second, used to read hundreds of metres.
    @Test("An hour on the flat, with the barometer's noise, climbs nothing")
    func noisyFlatClimbsNothing() {
        let wobble = [0.0, 0.4, -0.3, 0.5, 0.1, -0.5, 0.2, -0.1]
        let readings = (0..<3_600).map { wobble[$0 % wobble.count] }
        let accumulator = accumulated(readings)
        #expect(accumulator.elevation.ascent == 0)
        #expect(accumulator.elevation.descent == 0)
    }

    /// The wrist of #1287: ±1.5 m every second, which the raw threshold
    /// counted whole, both ways.
    @Test("An hour on the flat with the wrist's noise climbs a few metres at most")
    func wristNoiseOnTheFlat() {
        var noise = SeededNoise(seed: 563)
        let accumulator = accumulated((0..<3_600).map { _ in noise.next(within: 1.5) })
        #expect(accumulator.elevation.ascent <= 3)
        #expect(accumulator.elevation.descent <= 3)
    }

    @Test("The usual loop, with the wrist's noise, reads about 55 m each way")
    func noisyLoop() {
        let elevation = outing(drift: 0, absolute: false)
        #expect(abs(elevation.ascent - 55) <= 4)
        #expect(abs(elevation.descent - 55) <= 4)
    }

    /// The other half of #1287: the loop ended 64 m below its start. Without
    /// an absolute altitude the drift stays; with one, it is taken out.
    @Test("A drifting barometer, pulled by the absolute altitude, climbs what it descends")
    func driftCorrected() {
        let drifting = outing(drift: -60, absolute: false)
        #expect(drifting.descent - drifting.ascent > 40)

        let corrected = outing(drift: -60, absolute: true)
        #expect(abs(corrected.ascent - corrected.descent) <= 6)
        #expect(abs(corrected.ascent - 55) <= 6)
        #expect(abs(corrected.descent - 55) <= 6)
    }

    @Test("The absolute altitude's first reading and its jumps move the reference, not the climb")
    func referenceStepsCountNothing() {
        var accumulator = ElevationAccumulator()
        for second in 0..<1_200 {
            let time = TimeInterval(second)
            _ = accumulator.add(relativeAltitude: 0, at: time)
            // From the fifth minute 300 m, then a new fix 40 m higher.
            guard second >= 300 else { continue }
            let altitude: Double = second < 600 ? 300 : 340
            _ = accumulator.add(absoluteAltitude: altitude, accuracy: 5, at: time)
        }
        #expect(accumulator.elevation == .zero)
    }

    @Test("An absolute altitude too inaccurate to trust is left out")
    func inaccurateAbsoluteIgnored() {
        var accumulator = ElevationAccumulator()
        for second in 0..<1_200 {
            let time = TimeInterval(second)
            _ = accumulator.add(relativeAltitude: 0, at: time)
            let altitude = 100 + Double(second) / 60
            _ = accumulator.add(absoluteAltitude: altitude, accuracy: 50, at: time)
        }
        #expect(accumulator.elevation == .zero)
    }

    @Test("A noisy climb then descent gives each its own, close to the terrain")
    func climbThenDescent() {
        // 100 m up then 100 m down, 10 cm a second, ±0.4 m of noise.
        let noise = [0.0, 0.4, -0.4, 0.2, -0.2]
        let up = (0...1_000).map { Double($0) / 10 }
        let down = (0...1_000).map { 100 - Double($0) / 10 }
        let readings = (up + down).enumerated().map { $0.element + noise[$0.offset % noise.count] }

        let accumulator = accumulated(readings)

        #expect(abs(accumulator.elevation.ascent - 100) <= ElevationAccumulator.threshold + 1)
        #expect(abs(accumulator.elevation.descent - 100) <= ElevationAccumulator.threshold + 1)
    }

    @Test("A slow drift under the threshold counts nothing")
    func driftUnderThreshold() {
        let accumulator = accumulated(stride(from: 0, through: 2.9, by: 0.1).map { $0 })
        #expect(accumulator.elevation.ascent == 0)
    }

    @Test("A flat or descending-only walk has zero gain")
    func noGainWhenFlatOrDown() {
        let accumulator = accumulated(held([10, 4, 4]))
        #expect(accumulator.elevation.ascent == 0)
        #expect(abs(accumulator.elevation.descent - 6) < 0.01)
    }
}

/// A repeatable noise (SplitMix64), so a replay reads the same on every run.
private struct SeededNoise {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    /// A value spread evenly between `-amplitude` and `amplitude`.
    mutating func next(within amplitude: Double) -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        mixed ^= mixed >> 31
        let unit = Double(mixed >> 11) / Double(1 << 53)
        return (unit * 2 - 1) * amplitude
    }
}

/// Each leg's climb and descent out of the outing's (issues #535, #564).
@Suite("ClimbTrail")
struct ClimbTrailTests {
    private let start = Date(timeIntervalSince1970: 1_760_961_600)

    private func at(_ minutes: Double) -> Date {
        start.addingTimeInterval(minutes * 60)
    }

    private func up(_ ascent: Double, down descent: Double = 0) -> Elevation {
        Elevation(ascent: ascent, descent: descent)
    }

    @Test("A leg climbs and descends what the outing did between its two ends")
    func legClimb() {
        var trail = ClimbTrail()
        trail.record(up(0), at: at(0))
        trail.record(up(40), at: at(10))
        trail.record(up(70, down: 10), at: at(20))
        trail.record(up(85, down: 60), at: at(30))
        #expect(trail.total == up(85, down: 60))
        #expect(trail.elevation(from: at(0), to: at(15)) == up(40))
        #expect(trail.elevation(from: at(15), to: at(30)) == up(45, down: 60))
        #expect(trail.elevation(from: at(-5), to: at(40)) == up(85, down: 60))
    }

    @Test("Nothing before the first reading, and no reading rewrites the past")
    func edges() {
        var trail = ClimbTrail()
        #expect(trail.total == .zero)
        #expect(trail.elevation(from: at(0), to: at(10)) == .zero)
        trail.record(up(30), at: at(10))
        trail.record(up(5), at: at(5))
        #expect(trail.total == up(30))
        #expect(trail.elevation(from: at(10), to: at(5)) == .zero)
    }

    /// #1481: on the flat the barometer repeats itself for hours.
    @Test("A reading that changes nothing is not kept, and nothing is lost")
    func repeatsAreDropped() {
        var trail = ClimbTrail()
        trail.record(up(10), at: at(0))
        trail.record(up(10), at: at(1))
        trail.record(up(10), at: at(2))
        trail.record(up(25), at: at(3))
        #expect(trail.samples.count == 2)
        #expect(trail.elevation(from: at(1.5), to: at(3)) == up(15))
        #expect(trail.total == up(25))
    }
}

@Suite("Elevation")
struct ElevationTests {
    @Test("Two stretches add up climb with climb, descent with descent")
    func adding() {
        var total = Elevation(ascent: 10, descent: 4)
        total += Elevation(ascent: 5, descent: 6)
        #expect(total == Elevation(ascent: 15, descent: 10))
    }
}

@Suite("Elevation text")
struct ElevationTextTests {
    @Test("Each half shows from a metre, both or neither")
    func text() {
        #expect(Elevation.zero.text == nil)
        #expect(Elevation.zero.spokenText == nil)
        #expect(Elevation(ascent: 1_249.6, descent: 0).text == "↑ \(1_250.groupedText()) m")
        #expect(Elevation(ascent: 0.2, descent: 12).spokenText == "12 mètres de descente")
    }
}
