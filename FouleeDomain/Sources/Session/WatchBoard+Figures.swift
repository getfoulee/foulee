import Foundation

/// Each figure the board may show (#1228), with its unit and its words for
/// VoiceOver: « 12:04 » alone is read as a time of day, « kcal » letter by
/// letter (#600). The board's labels are metric (« allure /km », « km/h »),
/// so the words said for them are too.
nonisolated extension WatchWorkoutMetrics {
    private typealias Figure = WatchBoard.Figure

    func pace(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(recentPaceFigure ?? unknownFigureText),
            unit: paceIsAverage ? kitText("allure moy. /km", locale: locale) : kitText("allure /km", locale: locale),
            spoken: recentPaceSecondsPerKm.map { pace in
                let spoken = spokenPaceText(secondsPerKm: pace, units: .metric, locale: locale)
                return paceIsAverage
                    ? kitText("allure moyenne \(spoken)", locale: locale)
                    : kitText("allure \(spoken)", locale: locale)
            } ?? kitText("allure inconnue", locale: locale)
        )
    }

    /// The session's kilometres at the top, for a walk or a run alone: the
    /// figure read most, at the top's size. The cadence then takes its place
    /// in the session's line (`WatchBoard.Session.stepCadence`).
    func sessionKilometres(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(distanceKm.kmValue(locale: locale)),
            unit: "km",
            spoken: spokenDistanceText(km: distanceKm, units: .metric, locale: locale)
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
        let distance = spokenDistanceText(km: activityTotals.distanceKm, units: .metric, locale: locale)
        let (unit, spoken) = switch activity {
        case .running: (kitText("km de course", locale: locale), kitText("\(distance) de course", locale: locale))
        case .walking: (kitText("km de marche", locale: locale), kitText("\(distance) de marche", locale: locale))
        default: (kitText("km de l'étape", locale: locale), kitText("\(distance) de l'étape", locale: locale))
        }
        return Figure(value: .text(activityTotals.distanceKm.kmValue(locale: locale)), unit: unit, spoken: spoken)
    }

    func climb(_ locale: Locale) -> WatchBoard.Figure {
        let meters = Int(climbMeters.rounded())
        return Figure(
            value: .text("\(meters)"),
            unit: kitText("m de montée", locale: locale),
            spoken: kitText("\(meters) mètres de montée", locale: locale)
        )
    }

    func descent(_ locale: Locale) -> WatchBoard.Figure {
        let meters = Int(descentMeters.rounded())
        return Figure(
            value: .text(meters.groupedText(locale: locale)),
            unit: kitText("m de descente", locale: locale),
            spoken: kitText("\(meters) mètres de descente", locale: locale)
        )
    }

    func speed(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(recentPaceSecondsPerKm.map { "\(Int((3_600 / $0).rounded()))" } ?? unknownFigureText),
            unit: paceIsAverage ? kitText("km/h moy.", locale: locale) : "km/h",
            spoken: recentPaceSecondsPerKm.map { spokenSpeedText(secondsPerKm: $0, units: .metric) }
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
            value: .text(recentPaceSecondsPerKm.map {
                pacePer100mText(secondsPerKm: $0).replacingOccurrences(of: "/100\u{00A0}m", with: "")
            } ?? unknownFigureText),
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
