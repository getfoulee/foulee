import Foundation

/// Each figure the board may show (#1228), with its unit and its words for
/// VoiceOver: « 12:04 » alone is read as a time of day, « kcal » letter by
/// letter (#600).
nonisolated extension WatchWorkoutMetrics {
    private typealias Figure = WatchBoard.Figure

    private static let unknown = "—"

    func pace(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(recentPaceFigure ?? Self.unknown),
            unit: kitText("allure /km", locale: locale),
            spoken: recentPaceSecondsPerKm.map { kitText("allure \(spokenPaceText(secondsPerKm: $0, locale: locale))", locale: locale) }
                ?? kitText("allure inconnue", locale: locale)
        )
    }

    func stepCadence(_ locale: Locale) -> WatchBoard.Figure {
        let cadence = cadencePerMinute(steps: steps, over: elapsed)
        return Figure(
            value: .text(cadence.map { "\($0)" } ?? Self.unknown),
            unit: kitText("pas/min", locale: locale),
            spoken: spokenCadenceText(steps: steps, over: elapsed, locale: locale) ?? kitText("cadence inconnue", locale: locale)
        )
    }

    func sportKilometres(_ locale: Locale, unit: String? = nil) -> WatchBoard.Figure {
        Figure(
            value: .text(activityTotals.distanceKm.kmValue(locale: locale)),
            unit: unit ?? MetricID.distance.unit,
            spoken: MetricID.distance.spokenText(activityTotals.distanceKm, locale: locale)
        )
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
            value: .text(recentPaceSecondsPerKm.map { "\(Int((3_600 / $0).rounded()))" } ?? Self.unknown),
            unit: "km/h",
            spoken: recentPaceSecondsPerKm.map { spokenSpeedText(secondsPerKm: $0) } ?? kitText("vitesse inconnue", locale: locale)
        )
    }

    func watts(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(power.map { "\($0)" } ?? Self.unknown),
            unit: kitText("watts", locale: locale),
            spoken: power.map { kitText("\($0) watts", locale: locale) } ?? kitText("puissance inconnue", locale: locale)
        )
    }

    func pedalCadence(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(cadence.map { "\($0)" } ?? Self.unknown),
            unit: kitText("tr/min", locale: locale),
            spoken: cadence.map { kitText("\($0) tours par minute", locale: locale) } ?? kitText("cadence inconnue", locale: locale)
        )
    }

    func lengths(_ locale: Locale) -> WatchBoard.Figure {
        Figure(value: .text("\(laps)"), unit: kitText("longueurs", locale: locale), spoken: kitText("\(laps) longueurs", locale: locale))
    }

    func swolfFigure(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(swolf.map { "\($0)" } ?? Self.unknown),
            unit: "SWOLF",
            spoken: swolf.map { kitText("SWOLF \($0)", locale: locale) } ?? kitText("SWOLF inconnu", locale: locale)
        )
    }

    func pacePer100m(_ locale: Locale) -> WatchBoard.Figure {
        Figure(
            value: .text(recentPaceSecondsPerKm.map {
                pacePer100mText(secondsPerKm: $0).replacingOccurrences(of: "/100\u{00A0}m", with: "")
            } ?? Self.unknown),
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
