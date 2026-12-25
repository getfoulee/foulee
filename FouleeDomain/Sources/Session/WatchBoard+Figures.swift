import Foundation

/// Each figure the board may show (#1228), with its unit and its words for
/// VoiceOver: « 12:04 » alone is read as a time of day, « kcal » letter by
/// letter (#600). A distance, a pace, a speed and a climb are in the units
/// of `locale`'s system, the figure, its label and its words together.
nonisolated extension WatchWorkoutMetrics {
    private typealias Figure = WatchBoard.Figure

    func pace(_ locale: Locale) -> WatchBoard.Figure {
        let units = UnitSystem(locale: locale)
        let unit = units.distance.symbol
        return Figure(
            value: .text(recentPaceFigure(in: units) ?? unknownFigureText),
            unit: paceIsAverage ? kitText("allure moy. /\(unit)", locale: locale) : kitText("allure /\(unit)", locale: locale),
            spoken: recentPaceSecondsPerKm.map { pace in
                let spoken = spokenPaceText(secondsPerKm: pace, units: units, locale: locale)
                return paceIsAverage
                    ? kitText("allure moyenne \(spoken)", locale: locale)
                    : kitText("allure \(spoken)", locale: locale)
            } ?? kitText("allure inconnue", locale: locale)
        )
    }

    /// The session's kilometres or miles at the top, for a walk or a run
    /// alone: the figure read most, at the top's size. The cadence then takes
    /// its place in the session's line (`WatchBoard.Session.stepCadence`).
    func sessionKilometres(_ locale: Locale) -> WatchBoard.Figure {
        let units = UnitSystem(locale: locale)
        return Figure(
            value: .text(distanceValue(km: distanceKm, units: units, locale: locale)),
            unit: units.distance.symbol,
            spoken: spokenDistanceText(km: distanceKm, units: units, locale: locale)
        )
    }

    /// The pedometer's live cadence of the portion under way, so the figure
    /// moves when the wearer speeds up; the outing's average when the
    /// pedometer has nothing fresh (#1328).
    func stepCadence(_ locale: Locale) -> WatchBoard.Figure {
        // Both fall back together: the two refuse the same rates.
        let cadence = liveStepsPerSecond.flatMap(cadencePerMinute(stepsPerSecond:))
            ?? cadencePerMinute(steps: steps, over: elapsed)
        let spoken = liveStepsPerSecond.flatMap { spokenCadenceText(stepsPerSecond: $0, locale: locale) }
            ?? spokenCadenceText(steps: steps, over: elapsed, locale: locale)
        return Figure(
            value: .text(cadence.map { "\($0)" } ?? unknownFigureText),
            unit: kitText("pas/min", locale: locale),
            spoken: spoken ?? kitText("cadence inconnue", locale: locale)
        )
    }

    /// The leg in flight's pedometer cadence, in steps a second; `nil` once
    /// it is stale or the outing has stopped.
    private var liveStepsPerSecond: Double? {
        guard let leg = legs.last, leg.end == nil else { return nil }
        return leg.liveCadence
    }

    /// The sport's own kilometres after a change of sport: « km de marche »,
    /// « km de course », never a second bare « km » beside the session's
    /// (#1328).
    func sportKilometres(_ locale: Locale) -> WatchBoard.Figure {
        let units = UnitSystem(locale: locale)
        let symbol = units.distance.symbol
        let distance = spokenDistanceText(km: activityTotals.distanceKm, units: units, locale: locale)
        // One key for the label and for the words: « km de course », « 2,4
        // kilomètres de course ».
        let (unit, spoken) = switch activity {
        case .running: (kitText("\(symbol) de course", locale: locale), kitText("\(distance) de course", locale: locale))
        case .walking: (kitText("\(symbol) de marche", locale: locale), kitText("\(distance) de marche", locale: locale))
        default: (kitText("\(symbol) de l'étape", locale: locale), kitText("\(distance) de l'étape", locale: locale))
        }
        let value = distanceValue(km: activityTotals.distanceKm, units: units, locale: locale)
        return Figure(value: .text(value), unit: unit, spoken: spoken)
    }

    func climb(_ locale: Locale) -> WatchBoard.Figure {
        let units = UnitSystem(locale: locale)
        return Figure(
            value: .text("\(elevationCount(meters: climbMeters, units: units))"),
            unit: kitText("\(units.climb.symbol) de montée", locale: locale),
            spoken: spokenElevationText(meters: climbMeters, .up, units: units, locale: locale)
        )
    }

    func descent(_ locale: Locale) -> WatchBoard.Figure {
        let units = UnitSystem(locale: locale)
        return Figure(
            value: .text(elevationCount(meters: descentMeters, units: units).groupedText(locale: locale)),
            unit: kitText("\(units.climb.symbol) de descente", locale: locale),
            spoken: spokenElevationText(meters: descentMeters, .down, units: units, locale: locale)
        )
    }

    func speed(_ locale: Locale) -> WatchBoard.Figure {
        let units = UnitSystem(locale: locale)
        let unit = units.distance.speedSymbol
        return Figure(
            value: .text(recentPaceSecondsPerKm.map { "\(speedValue(secondsPerKm: $0, units: units))" } ?? unknownFigureText),
            unit: paceIsAverage ? kitText("\(unit) moy.", locale: locale) : unit,
            spoken: recentPaceSecondsPerKm.map { spokenSpeedText(secondsPerKm: $0, units: units, locale: locale) }
                ?? kitText("vitesse inconnue", locale: locale)
        )
    }

    func watts(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(power.map { "\($0)" } ?? unknownFigureText),
            unit: kitText("watts", locale: locale),
            spoken: power.map { kitText("\($0) watts", locale: locale) } ?? kitText("puissance inconnue", locale: locale)
        )
    }

    func pedalCadence(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(cadence.map { "\($0)" } ?? unknownFigureText),
            unit: kitText("tr/min", locale: locale),
            spoken: cadence.map { kitText("\($0) tours par minute", locale: locale) } ?? kitText("cadence inconnue", locale: locale)
        )
    }

    func lengths(_ locale: Locale) -> WatchBoard.Figure {
        Figure(value: .text("\(laps)"), unit: kitText("longueurs", locale: locale), spoken: kitText("\(laps) longueurs", locale: locale))
    }

    func swolfFigure(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(swolf.map { "\($0)" } ?? unknownFigureText),
            unit: "SWOLF",
            spoken: swolf.map { kitText("SWOLF \($0)", locale: locale) } ?? kitText("SWOLF inconnu", locale: locale)
        )
    }

    func pacePer100m(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            // Per 100 m in every region: a swim's pace follows the pool.
            value: .text(recentPaceSecondsPerKm.map { paceFigure(secondsPerKm: $0 / 10, units: .metric) } ?? unknownFigureText),
            unit: "/100 m",
            spoken: recentPaceSecondsPerKm.map { spokenPacePer100mText(secondsPerKm: $0, locale: locale) }
                ?? kitText("allure inconnue", locale: locale)
        )
    }

    func strokeCount(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text("\(strokes)"),
            unit: kitText("mouvements", locale: locale),
            spoken: kitText("\(strokes) mouvements de bras", locale: locale)
        )
    }

    func runCount(_ locale: Locale) -> WatchBoard.Figure {
        let count = runs ?? 0
        return Figure(
            value: .text("\(count)"),
            unit: kitText("descentes", locale: locale),
            spoken: kitText("\(count) descentes", locale: locale)
        )
    }

    func duration(_ locale: Locale) -> WatchBoard.Figure {
        Figure(value: .sessionClock, unit: kitText("durée", locale: locale), spoken: spokenDurationText(seconds: elapsed, locale: locale))
    }

    func calories(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text("\(activeCalories)"),
            unit: MetricID.calories.unit,
            spoken: MetricID.calories.spokenText(Double(activeCalories), locale: locale)
        )
    }
}
