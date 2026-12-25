import Foundation

/// One figure of a finished session, as its sport decides (#902): « 18
/// séries », « 4 200 kg », « 24 km/h ».
///
/// Written three ways, because the screens that show it do not say it alike:
/// a card shows `title` over `value`, a line of text `text`, VoiceOver
/// `spokenTitle` and `spokenValue`.
nonisolated public struct SessionFigure: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Hashable, Sendable {
        /// A strength session's sets, its exercises and the load it moved.
        case sets
        case exercises
        case volume
        /// An interval session's efforts, their time and the best of them.
        case repetitions
        case effortTime
        case bestRepetition
        case distance
        /// Minutes per kilometre, on foot.
        case pace
        /// Kilometres per hour, on a bike or on snow, and the top speed.
        case speed
        case maxSpeed
        /// Minutes per 100 metres, in the water.
        case swimPace
        /// The runs down the slope, on skis or a board.
        case runs
        case steps
        case climb
        case descent
        case calories
    }

    public let kind: Kind
    /// The card's label: « Séries ».
    public let title: String
    /// The card's figure: « 18 ».
    public let value: String
    /// The figure inside a line of text: « 18 séries ».
    public let text: String
    /// What VoiceOver says for `title`, where the written one reads wrong.
    public let spokenTitle: String
    /// What VoiceOver says for `value`: « 4 200 kilogrammes ».
    public let spokenValue: String

    public var id: Kind { kind }

    /// What the watch counted beyond Santé (#903): a strength session's sets
    /// or an interval session's efforts, which the detail shows above its
    /// sets rather than among the other figures.
    public var isContent: Bool {
        switch kind {
        case .sets, .exercises, .volume, .repetitions, .effortTime, .bestRepetition: true
        case .distance, .pace, .speed, .maxSpeed, .swimPace, .runs, .steps, .climb, .descent, .calories: false
        }
    }

    init(kind: Kind, title: String, value: String, text: String? = nil, spokenTitle: String? = nil, spokenValue: String? = nil) {
        self.kind = kind
        self.title = title
        self.value = value
        self.text = text ?? value
        self.spokenTitle = spokenTitle ?? title
        self.spokenValue = spokenValue ?? text ?? value
    }
}

/// Which figures a finished session shows, from its sport (#902).
///
/// One rule for the detail, the Bilan, the share card and the notification:
/// the sport's descriptor says what it measures (`capabilities`) and how its
/// speed is written (`speedDisplay`); what the watch counted beyond Santé
/// (`SessionDetail`) comes first. A figure the sport does not measure, or
/// one that is zero, is left out: no « 0,0 km » under a strength session, no
/// « — » for a pace that cannot be.
///
/// The duration is not among them: every screen shows it on its own.
nonisolated public enum SessionFigures {
    /// What a sport Foulée cannot name is assumed to measure: what a walk or a
    /// run does, each figure still left out when it is zero.
    static let unnamedCapabilities: SportDescriptor.Capabilities = [.distance, .steps, .elevation]

    /// The figures of `summary`, in the order they are shown: its sets or
    /// its repetitions first, then the distance and how fast, the climb, the
    /// steps and the calories.
    ///
    /// `details` are what the watch sent for the summary's legs; `steps`
    /// stands in for `summary.steps` when the detail counted them in Santé;
    /// `maxSpeedKmh` is the top speed the route says, for a sport told by
    /// its speed.
    public static func figures(
        of summary: WorkoutSummary,
        details: [SessionDetail] = [],
        steps: Int? = nil,
        maxSpeedKmh: Double? = nil,
        locale: Locale = .app
    ) -> [SessionFigure] {
        let descriptor = summary.activity.sport?.descriptor
        let capabilities = descriptor?.capabilities ?? unnamedCapabilities
        var figures = strength(details.compactMap(\.strength).flatMap(\.sets), locale: locale)
        figures += intervals(details.compactMap(\.intervals).flatMap(\.self), locale: locale)
        if capabilities.contains(.distance) {
            figures += distance(of: summary, descriptor: descriptor, maxSpeedKmh: maxSpeedKmh, locale: locale)
        }
        if capabilities.contains(.runs), let runs = runs(of: summary, locale: locale) {
            figures.append(runs)
        }
        if capabilities.contains(.elevation) {
            figures += elevation(of: summary, locale: locale)
        }
        let steps = steps ?? summary.steps
        if capabilities.contains(.steps), steps > 0 {
            figures.append(SessionFigure(
                kind: .steps,
                title: MetricID.steps.title,
                value: steps.groupedText(locale: locale),
                text: MetricID.steps.formattedWithUnit(Double(steps)),
                spokenValue: MetricID.steps.spokenText(Double(steps), locale: locale)
            ))
        }
        // A Garmin outing Santé does not have yet has no energy: none shown.
        if summary.activeCalories > 0, !GarminPendingOutings.isPending(summary) {
            figures.append(SessionFigure(
                kind: .calories,
                title: MetricID.calories.title,
                value: summary.caloriesText,
                spokenValue: MetricID.calories.spokenText(Double(summary.activeCalories), locale: locale)
            ))
        }
        return figures
    }

    /// The kinds a one-line summary picks from (#905): what the session was,
    /// how far and how fast, the climb, the calories.
    static let headlineKinds: Set<SessionFigure.Kind> = [
        .sets, .volume, .repetitions, .distance, .speed, .swimPace, .runs, .climb, .descent, .calories
    ]

    /// What a shared picture states after the duration (#1236): the detail's
    /// figures that say how the session went — its distance, its pace or
    /// speed, its climb, its calories — four at most. The steps stay out, a
    /// picture is not a pedometer.
    static let shareKinds: Set<SessionFigure.Kind> = [
        .sets, .volume, .repetitions, .distance, .pace, .speed, .swimPace, .runs, .climb, .calories
    ]

    public static func share(of summary: WorkoutSummary, details: [SessionDetail] = [], locale: Locale = .app) -> [SessionFigure] {
        Array(figures(of: summary, details: details, locale: locale).filter { shareKinds.contains($0.kind) }.prefix(4))
    }

    /// The two or three figures a line of the Bilan says of `summary` (#905):
    /// « 18 séries · 4 200 kg · 210 kcal », « 5,2 km · ↑ 120 m · ↓ 115 m ».
    public static func headline(of summary: WorkoutSummary, details: [SessionDetail] = [], locale: Locale = .app) -> [SessionFigure] {
        Array(figures(of: summary, details: details, locale: locale).filter { headlineKinds.contains($0.kind) }.prefix(3))
    }

    /// What the detail's grid adds under its hero (#1312): the figures the
    /// headline has not already said, without the sets and the efforts, which
    /// have their own section.
    public static func remaining(
        of summary: WorkoutSummary,
        details: [SessionDetail] = [],
        steps: Int? = nil,
        maxSpeedKmh: Double? = nil,
        locale: Locale = .app
    ) -> [SessionFigure] {
        let said = Set(headline(of: summary, details: details, locale: locale).map(\.kind))
        return figures(of: summary, details: details, steps: steps, maxSpeedKmh: maxSpeedKmh, locale: locale)
            .filter { !$0.isContent && !said.contains($0.kind) }
    }

    // MARK: - Strength

    /// « 18 séries », « 5 exercices », « 4 200 kg ».
    public static func strength(_ sets: [StrengthSet], locale: Locale = .app) -> [SessionFigure] {
        guard !sets.isEmpty else { return [] }
        var figures = [SessionFigure(
            kind: .sets,
            title: kitText("Séries", locale: locale),
            value: "\(sets.count)",
            text: kitText("\(sets.count) séries", locale: locale)
        )]
        let exercises = Set(sets.compactMap(\.exercise)).count
        if exercises > 0 {
            figures.append(SessionFigure(
                kind: .exercises,
                title: kitText("Exercices", locale: locale),
                value: "\(exercises)",
                text: kitText("\(exercises) exercices", locale: locale)
            ))
        }
        let volume = StrengthProgress.volumeKilograms(of: sets)
        if volume >= 1 {
            // To the whole kilogram or the whole pound.
            let unit = UnitSystem(locale: locale).load
            let total = Measurement(value: (volume / unit.kilograms).rounded(), unit: unit.dimension)
            figures.append(SessionFigure(
                kind: .volume,
                title: kitText("Volume", locale: locale),
                value: "\(Int(total.value).groupedText(locale: locale))\u{00A0}\(unit.symbol)",
                spokenValue: total.formatted(
                    .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
                        .locale(locale)
                )
            ))
        }
        return figures
    }

    // MARK: - Distance and speed

    private static func distance(
        of summary: WorkoutSummary,
        descriptor: SportDescriptor?,
        maxSpeedKmh: Double?,
        locale: Locale
    ) -> [SessionFigure] {
        let km = summary.distanceKm
        guard km >= 0.01 else { return [] }
        // A swim is told in metres, as the watch tells it (#751).
        let meters = km * 1_000
        var figures = [descriptor?.family == .swimming
            ? SessionFigure(
                kind: .distance,
                title: kitText("Distance", locale: locale),
                value: "\(Int(meters.rounded()).groupedText(locale: locale))\u{00A0}m",
                spokenValue: spokenMetersText(meters, locale: locale)
            )
            : SessionFigure(
                kind: .distance,
                title: kitText("Distance", locale: locale),
                value: km.kmText(locale: locale),
                text: km.kmText(fractionDigits: 1, locale: locale),
                spokenValue: spokenDistanceText(km: km, units: UnitSystem(locale: locale), locale: locale)
            )]
        let duration = summary.durationSeconds
        // Too short a stretch to divide says nothing (`paceText(overKm:)`).
        guard duration.paceText(overKm: km) != nil else { return figures }
        let display = descriptor?.summarySpeedDisplay ?? .pace
        figures += speed(secondsPerKm: duration / km, display: display, maxSpeedKmh: maxSpeedKmh, locale: locale)
        return figures
    }

    /// The pace, the speed or the pace per 100 m, as the sport writes it.
    private static func speed(
        secondsPerKm: TimeInterval,
        display: SportDescriptor.SpeedDisplay,
        maxSpeedKmh: Double?,
        locale: Locale
    ) -> [SessionFigure] {
        var figures: [SessionFigure] = []
        let units = UnitSystem(locale: locale)
        switch display {
        case .pace:
            figures.append(SessionFigure(
                kind: .pace,
                title: kitText("Allure", locale: locale),
                value: paceText(secondsPerKm: secondsPerKm, roundedTo: 1, units: units),
                spokenValue: spokenPaceText(secondsPerKm: secondsPerKm, units: units, locale: locale)
            ))
        case .speed:
            figures.append(SessionFigure(
                kind: .speed,
                title: kitText("Vitesse", locale: locale),
                value: speedText(secondsPerKm: secondsPerKm, units: units),
                spokenValue: spokenSpeedText(secondsPerKm: secondsPerKm, units: units)
            ))
            // The top speed, from the route, when it is above the average.
            if let maxSpeedKmh, maxSpeedKmh > 3_600 / secondsPerKm {
                let top = 3_600 / maxSpeedKmh
                figures.append(SessionFigure(
                    kind: .maxSpeed,
                    title: kitText("Vitesse max", locale: locale),
                    value: speedText(secondsPerKm: top, units: units),
                    text: kitText("max \(speedText(secondsPerKm: top, units: units))", locale: locale),
                    spokenValue: spokenSpeedText(secondsPerKm: top, units: units)
                ))
            }
        case .per100m:
            figures.append(SessionFigure(
                kind: .swimPace,
                title: kitText("Allure", locale: locale),
                value: pacePer100mText(secondsPerKm: secondsPerKm),
                spokenValue: spokenPacePer100mText(secondsPerKm: secondsPerKm, locale: locale)
            ))
        case .none:
            break
        }
        return figures
    }

    /// « 8 descentes », when the watch counted them (#755).
    private static func runs(of summary: WorkoutSummary, locale: Locale) -> SessionFigure? {
        guard let runs = summary.runs, runs > 0 else { return nil }
        return SessionFigure(
            kind: .runs,
            title: kitText("Descentes", locale: locale),
            value: "\(runs)",
            text: kitText("\(runs) descentes", locale: locale)
        )
    }

    /// « Montée » and « Descente » in words, never « D+ » and « D− » (#1299).
    private static func elevation(of summary: WorkoutSummary, locale: Locale) -> [SessionFigure] {
        var figures: [SessionFigure] = []
        if let climb = summary.climbText, let spoken = summary.climbSpokenText {
            figures.append(SessionFigure(kind: .climb, title: kitText("Montée", locale: locale), value: climb, spokenValue: spoken))
        }
        if let descent = summary.descentText, let spoken = summary.descentSpokenText {
            figures.append(SessionFigure(kind: .descent, title: kitText("Descente", locale: locale), value: descent, spokenValue: spoken))
        }
        return figures
    }

    /// « 400 mètres », « 1,5 kilomètre ».
    private static func spokenMetersText(_ meters: Double, locale: Locale) -> String {
        let measurement = meters >= 1_000
            ? Measurement(value: meters / 1_000, unit: UnitLength.kilometers)
            : Measurement(value: meters.rounded(), unit: UnitLength.meters)
        return measurement.formatted(
            .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
                .locale(locale)
        )
    }
}

// MARK: - Intervals

nonisolated extension SessionFigures {
    /// « 10 × 400 m », the time spent in effort, and the best effort.
    public static func intervals(_ steps: [IntervalStepRecord], locale: Locale = .app) -> [SessionFigure] {
        let efforts = steps.filter { $0.kind == .work }
        guard !efforts.isEmpty else { return [] }
        let goal = sharedGoal(of: efforts)
        var figures = [repetitions(efforts.count, goal: goal, locale: locale)]
        let effort = efforts.reduce(0) { $0 + $1.duration }
        figures.append(SessionFigure(
            kind: .effortTime,
            title: kitText("Effort", locale: locale),
            value: shortDurationText(seconds: effort, locale: locale),
            text: kitText("\(shortDurationText(seconds: effort, locale: locale)) d'effort", locale: locale),
            spokenValue: spokenDurationText(seconds: effort, locale: locale)
        ))
        if let best = best(of: efforts, goal: goal, locale: locale) {
            figures.append(best)
        }
        return figures
    }

    private static func repetitions(_ count: Int, goal: IntervalPlan.Goal?, locale: Locale) -> SessionFigure {
        let title = kitText("Répétitions", locale: locale)
        guard let goal else {
            return SessionFigure(kind: .repetitions, title: title, value: "\(count)", text: kitText("\(count) répétitions", locale: locale))
        }
        let value = "\(count)\u{00A0}×\u{00A0}\(goal.label(locale: locale))"
        let spokenGoal = switch goal {
        case .time(let seconds): spokenDurationText(seconds: seconds, locale: locale)
        case .distance(let meters): spokenMetersText(meters, locale: locale)
        case .open: goal.label(locale: locale)
        }
        return SessionFigure(
            kind: .repetitions,
            title: title,
            value: value,
            spokenValue: kitText("\(count) répétitions de \(spokenGoal)", locale: locale)
        )
    }

    /// The best effort, among two or more: the fastest over a distance, the
    /// longest over a time. `nil` when they cannot be told apart.
    private static func best(of efforts: [IntervalStepRecord], goal: IntervalPlan.Goal?, locale: Locale) -> SessionFigure? {
        guard efforts.count > 1 else { return nil }
        let title = kitText("Meilleure répétition", locale: locale)
        switch goal {
        case .distance:
            guard let fastest = efforts.map(\.duration).min() else { return nil }
            let value = shortDurationText(seconds: fastest, locale: locale)
            return SessionFigure(
                kind: .bestRepetition,
                title: title,
                value: value,
                text: kitText("meilleure en \(value)", locale: locale),
                spokenValue: spokenDurationText(seconds: fastest, locale: locale)
            )
        case .time:
            let distances = efforts.compactMap(\.distanceMeters)
            guard distances.count == efforts.count, let longest = distances.max(), longest >= 1 else { return nil }
            let value = "\(Int(longest.rounded()).groupedText(locale: locale))\u{00A0}m"
            return SessionFigure(
                kind: .bestRepetition,
                title: title,
                value: value,
                text: kitText("meilleure à \(value)", locale: locale),
                spokenValue: spokenMetersText(longest, locale: locale)
            )
        case .open, nil:
            return nil
        }
    }

    /// The goal every effort was run to, read back from what was done: the
    /// same time, a multiple of the wrist's 15 s step, or the same distance,
    /// a multiple of its 50 m step. `nil` for efforts of different lengths
    /// or ended by hand.
    ///
    /// The time first: a timed effort ends on its second, while efforts of
    /// 30 s at the same speed can cover nearly the same distance.
    static func sharedGoal(of efforts: [IntervalStepRecord]) -> IntervalPlan.Goal? {
        guard let first = efforts.first else { return nil }
        let timeStep = IntervalPlan.Goal.timeStep
        let time = (first.duration / timeStep).rounded() * timeStep
        if time > 0, efforts.allSatisfy({ abs($0.duration - time) <= 1 }) {
            return .time(time)
        }
        let distances = efforts.compactMap(\.distanceMeters)
        guard distances.count == efforts.count, let meters = distances.first else { return nil }
        let distanceStep = IntervalPlan.Goal.distanceStep
        let distance = (meters / distanceStep).rounded() * distanceStep
        guard distance > 0, distances.allSatisfy({ abs($0 - distance) <= distance * 0.03 }) else { return nil }
        return .distance(meters: distance)
    }
}
