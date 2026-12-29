import FouleeDomain
import Foundation

/// What the live screen reads under the duration (#1418, maquettes « Course »
/// and « Vélo »): two figures the sport puts first, and the quieter ones it
/// also measures.
///
/// The sport's descriptor decides (#1230): the pace and the kilometres on
/// foot, the speed and the kilometres on a bike, the climb and the kilometres
/// on a hike, the estimated calories alone in a gym, which has no kilometres.
/// Without a pace yet it says why (#1311): « Calcul… » the first minute,
/// « GPS faible » when the fixes stop; never a figure it does not have.
nonisolated struct LiveFigures: Equatable {
    typealias Figure = LiveFigure

    /// One or two, the first the sport's lead.
    let main: [Figure]
    /// Steps, calories, climb and descent, where the sport has them and the
    /// main figures do not already say them.
    let secondary: [Figure]

    /// - Parameters:
    ///   - recentPace: over the last few hundred metres; `nil` before.
    ///   - lastFixElapsed: the outing's elapsed time at its latest GPS fix.
    ///   - heartRate: from a sensor paired with the iPhone (#1222); without
    ///     one the figure is left out, not dashed.
    ///   - stride: from a foot pod (#1223): the cadence and the power.
    ///   - units: what the distance, the pace, the speed and the climb are
    ///     written in: the region's.
    init(
        session: SessionRecord,
        recentPace: TimeInterval?,
        lastFixElapsed: TimeInterval?,
        heartRate: Int? = nil,
        stride: RunningSensorReading = RunningSensorReading(),
        units: UnitSystem = .current
    ) {
        let descriptor = session.activity.sport.descriptor
        self.init(
            Reading(
                steps: session.steps,
                distanceKm: session.distanceKm,
                calories: session.estimatedCalories,
                caloriesAreEstimated: true,
                climbMeters: session.elevationGainMeters,
                descentMeters: session.elevationLossMeters,
                pace: recentPace,
                gap: LivePaceGap(elapsed: session.elapsed, sport: descriptor, lastFixElapsed: lastFixElapsed),
                heartRate: heartRate.map { HeartRate(beatsPerMinute: $0) },
                stride: stride
            ),
            descriptor: descriptor,
            units: units
        )
    }

    /// The same choice for an outing mirrored from a watch (#1590), from the
    /// last figures it stated: a sport shows what it measures, never « 0 pas »
    /// in a gym or a pool.
    ///
    /// The pace and the speed are the outing's averages, the only ones honest
    /// between two deliveries (#298); the calories are the watch's own, not
    /// an estimate; the heart rate and its zone come with them. A Garmin
    /// states neither calories nor climb while it runs: none are drawn.
    init(snapshot: SessionSnapshot, device: MirroredDevice, units: UnitSystem = .current) {
        let isGarmin = device == .garmin
        self.init(
            Reading(
                steps: snapshot.steps,
                distanceKm: snapshot.distanceKm,
                calories: isGarmin ? nil : snapshot.activeCalories,
                caloriesAreEstimated: false,
                climbMeters: isGarmin ? nil : snapshot.climbMeters,
                descentMeters: isGarmin ? nil : snapshot.descentMeters,
                pace: snapshot.elapsed.secondsPerKm(overKm: snapshot.distanceKm),
                paceIsAverage: true,
                gap: .unknown,
                heartRate: HeartRate(beatsPerMinute: snapshot.heartRate, zone: snapshot.heartRateZone)
            ),
            descriptor: snapshot.activity.sport.descriptor,
            units: units
        )
    }

    private init(_ reading: Reading, descriptor: SportDescriptor, units: UnitSystem) {
        let lead = Self.lead(descriptor.liveBlockLead, reading: reading, units: units)
        main = descriptor.measuresDistance ? [lead, Self.distance(reading, units: units)] : [lead]
        secondary = Self.secondary(reading: reading, descriptor: descriptor, shown: Set(main.map(\.kind)), units: units)
    }

    /// What either source states: the iPhone's own session, or a watch's
    /// snapshot. `nil` where the source does not measure the figure.
    private struct Reading {
        var steps: Int
        var distanceKm: Double
        var calories: Int?
        var caloriesAreEstimated: Bool
        var climbMeters: Double?
        var descentMeters: Double?
        /// In seconds per kilometre; `nil` before there is one.
        var pace: TimeInterval?
        /// Over the whole outing rather than its last few hundred metres.
        var paceIsAverage = false
        var gap: LivePaceGap
        var heartRate: HeartRate?
        var stride = RunningSensorReading()
    }

    private struct HeartRate {
        var beatsPerMinute: Int?
        var zone: Int?
    }

    private static func distance(_ reading: Reading, units: UnitSystem) -> Figure {
        Figure(
            kind: .distance,
            value: distanceValue(km: reading.distanceKm, units: units),
            caption: String(localized: "Distance · \(units.distance.symbol)"),
            spoken: spokenDistanceText(km: reading.distanceKm, units: units)
        )
    }

    private static func lead(_ lead: LiveBlockLead, reading: Reading, units: UnitSystem) -> Figure {
        switch lead {
        case .climb:
            let caption = String(localized: "Montée · \(units.climb.symbol)")
            guard let climb = reading.climbMeters.map(wholeMeters) else {
                return Figure(kind: .climb, value: unknownFigureText, caption: caption, spoken: String(localized: "Montée inconnue"))
            }
            return Figure(
                kind: .climb,
                value: "\(elevationCount(meters: climb, units: units))",
                caption: caption,
                spoken: spokenElevationText(meters: climb, .up, units: units)
            )
        case .calories:
            return calories(reading, caption: reading.caloriesAreEstimated ? String(localized: "kcal estimées") : "kcal")
        case .speed:
            let unit = units.distance.speedSymbol
            let caption = reading.paceIsAverage ? String(localized: "Vitesse moyenne · \(unit)") : String(localized: "Vitesse · \(unit)")
            guard let pace = reading.pace else {
                return missing(.speed, caption: caption, gap: reading.gap, computing: String(localized: "Vitesse en cours de calcul"),
                               unknown: String(localized: "Vitesse inconnue"))
            }
            return Figure(
                kind: .speed,
                value: "\(speedValue(secondsPerKm: pace, units: units))",
                caption: caption,
                spoken: spokenSpeedText(secondsPerKm: pace, units: units)
            )
        case .pace:
            let unit = units.distance.symbol
            let caption = reading.paceIsAverage
                ? String(localized: "Allure moyenne · min/\(unit)")
                : String(localized: "Allure · min/\(unit)")
            // Too slow a pace says nothing (`paceText(overKm:)`).
            guard let pace = reading.pace, pace.secondsPerKm(overKm: 1) != nil else {
                return missing(.pace, caption: caption, gap: reading.gap, computing: String(localized: "Allure en cours de calcul"),
                               unknown: String(localized: "Allure inconnue"))
            }
            return Figure(
                kind: .pace,
                value: paceFigure(secondsPerKm: pace, units: units),
                caption: caption,
                spoken: spokenPaceText(secondsPerKm: pace, units: units)
            )
        }
    }

    /// The metres covered in full, as the live figures count them: the one
    /// under way is not shown yet.
    private static func wholeMeters(_ meters: Double) -> Double {
        meters.rounded(.towardZero)
    }

    /// The pace or the speed not known yet, and why.
    private static func missing(_ kind: Figure.Kind, caption: String, gap: LivePaceGap, computing: String, unknown: String) -> Figure {
        switch gap {
        case .computing:
            Figure(kind: kind, value: String(localized: "Calcul…"), caption: caption, spoken: computing, isPlaceholder: true)
        case .weakGPS:
            Figure(kind: kind, value: String(localized: "GPS faible"), caption: caption,
                   spoken: String(localized: "Signal GPS faible"), isPlaceholder: true)
        case .unknown:
            Figure(kind: kind, value: "—", caption: caption, spoken: unknown)
        }
    }

    /// A dash, not a measured zero, from a source that states no calories.
    private static func calories(_ reading: Reading, caption: String) -> Figure {
        guard let kcal = reading.calories else {
            return Figure(kind: .calories, value: unknownFigureText, caption: caption, spoken: String(localized: "Calories inconnues"))
        }
        return Figure(kind: .calories, value: "\(kcal)", caption: caption, spoken: MetricID.calories.spokenText(Double(kcal)))
    }

    /// Steps on foot, the calories, the heart rate a watch or a sensor states, and the
    /// climb and descent where the sport has them.
    private static func secondary(
        reading: Reading,
        descriptor: SportDescriptor,
        shown: Set<Figure.Kind>,
        units: UnitSystem
    ) -> [Figure] {
        var figures: [Figure] = []
        if descriptor.liveLead == .steps || descriptor.liveLead == .climb {
            figures.append(Figure(
                kind: .steps,
                value: reading.steps.groupedText(),
                caption: String(localized: "pas"),
                spoken: MetricID.steps.spokenText(Double(reading.steps))
            ))
        }
        if reading.calories != nil {
            figures.append(calories(reading, caption: "kcal"))
        }
        if let heartRate = reading.heartRate {
            // Spoken in words: VoiceOver spells « bpm » letter by letter.
            figures.append(Figure(
                kind: .heartRate,
                value: heartRate.beatsPerMinute.map { "\($0)" } ?? unknownFigureText,
                caption: HeartRateZones.liveUnitText(zone: heartRate.zone),
                spoken: spokenHeartRateText(heartRate.beatsPerMinute, zone: heartRate.zone)
            ))
        }
        figures += strideFigures(reading.stride)
        if descriptor.showsElevation, let up = reading.climbMeters.map(wholeMeters), let down = reading.descentMeters.map(wholeMeters) {
            let unit = units.climb.symbol
            figures.append(Figure(
                kind: .climb,
                value: "↑ \(elevationCount(meters: up, units: units)) \(unit)",
                caption: String(localized: "montée"),
                spoken: spokenElevationText(meters: up, .up, units: units)
            ))
            figures.append(Figure(
                kind: .descent,
                value: "↓ \(elevationCount(meters: down, units: units)) \(unit)",
                caption: String(localized: "descente"),
                spoken: spokenElevationText(meters: down, .down, units: units)
            ))
        }
        return figures.filter { !shown.contains($0.kind) }
    }

    /// What only a foot pod measures, while it does.
    private static func strideFigures(_ stride: RunningSensorReading) -> [Figure] {
        var figures: [Figure] = []
        if let steps = stride.stepsPerSecond,
           let cadence = cadencePerMinute(stepsPerSecond: steps),
           let spoken = spokenCadenceText(stepsPerSecond: steps) {
            figures.append(Figure(kind: .cadence, value: "\(cadence)", caption: String(localized: "pas/min"), spoken: spoken))
        }
        if let watts = stride.watts {
            figures.append(Figure(kind: .power, value: "\(watts)", caption: "W", spoken: String(localized: "\(watts) watts")))
        }
        return figures
    }
}

/// One figure of the live screen: its value, its caption and what VoiceOver says.
nonisolated struct LiveFigure: Equatable {
    enum Kind: Equatable {
        case pace, speed, climb, descent, distance, calories, steps, heartRate, cadence, power
    }

    let kind: Kind
    let value: String
    let caption: String
    let spoken: String
    /// « Calcul… » or « GPS faible » in place of the figure.
    var isPlaceholder = false
}
