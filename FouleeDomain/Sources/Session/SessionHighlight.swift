import Foundation

/// The one line an outing is announced with (issue #527): the most
/// encouraging thing its `SessionBenchmark` can truthfully say.
///
/// In order: a record, a pace better than usual, a climb bigger than usual,
/// a pace getting better, the distance or the climb of the month, the
/// regularity of the week — and, when none applies, the outing itself. The
/// climb counts as much as the distance: a hilly walk is an effort the pace
/// alone would hide. **Never a slower pace**: an outing that says nothing good on one
/// angle is told on the next, down to its own figures.
nonisolated public struct SessionHighlight: Equatable, Sendable {
    /// What the line is about. The notification after this one avoids it
    /// when another angle applies, so two outings in a row don't read the
    /// same.
    nonisolated enum Angle: String, Codable, Sendable {
        case record
        case pace
        case climb
        case trend
        case regularity
        case arrival
    }

    var angle: Angle
    public var title: String
    public var body: String

    /// Fewer earlier outings than this, and « the usual » is a guess.
    static let minimumSessions = 3
    /// The least gain on the usual pace worth stating: 2 %.
    static let minimumPaceGain = 0.02
    /// Below this, a climb is the lie of the land, not an effort.
    static let minimumClimbMeters = 30.0
    /// A climb a quarter above the usual one, and 20 m at least, is worth
    /// saying.
    static let minimumClimbGain = 0.25

    /// The line for `benchmark`, avoiding `previous` when another angle
    /// applies.
    ///
    /// A record is news and always told, whatever came before. The outing's
    /// own figures never displace an angle for being new: told twice, a
    /// faster walk still encourages more than a plain « recorded ».
    static func pick(for benchmark: SessionBenchmark, avoiding previous: Angle? = nil) -> SessionHighlight {
        let candidates = [
            record(benchmark),
            pace(benchmark),
            climb(benchmark),
            trend(benchmark),
            month(benchmark),
            monthClimb(benchmark),
            week(benchmark)
        ].compactMap { $0 }
        if let record = candidates.first(where: { $0.angle == .record }) { return record }
        return candidates.first { $0.angle != previous } ?? candidates.first ?? arrival(benchmark)
    }

    /// What the end screen of an outing recorded on this iPhone adds
    /// (issue #531): its highlight, once Santé has it, or `nil` when there is
    /// nothing to add — the screen already shows the outing's own figures.
    public static func ofOuting(
        from start: Date,
        to end: Date,
        among workouts: [WorkoutSummary],
        calendar: Calendar = .iso8601Monday
    ) -> SessionHighlight? {
        let outing = WorkoutDeduplication.collapsingOverlaps(OutingGrouping.groupingLegs(workouts))
            .first { $0.startedAt < end && start < $0.endedAt }
        guard let outing else { return nil }
        let highlight = pick(for: SessionBenchmark.make(for: outing, among: workouts, calendar: calendar))
        return highlight.angle == .arrival ? nil : highlight
    }

    /// A strength or interval session told by what the watch counted
    /// (#906): a load record when one fell, its sets and volume or its
    /// repetitions otherwise. `nil` when the watch sent nothing for it.
    ///
    /// `details` are the outing's own, `all` every detail kept, for the
    /// records.
    static func content(of outing: WorkoutSummary, details: [SessionDetail], among all: [SessionDetail]) -> SessionHighlight? {
        let line = SessionFigures.headline(of: outing, details: details)
            .filter(\.isContent)
            .map(\.text)
            .joined(separator: ", ")
        guard !line.isEmpty else { return nil }
        let record = details.lazy.compactMap { detail in
            StrengthProgress.records(in: detail, among: all).first.map { (detail, $0) }
        }.first
        if let (detail, record) = record {
            return SessionHighlight(
                angle: .record,
                title: kitText("Nouveau record : \(detail.exerciseName(record.exercise))"),
                body: kitText("\(loadText(kilograms: record.loadKilograms)), ta charge la plus lourde. \(line).")
            )
        }
        let minutes = durationText(minutes: Int((outing.durationSeconds / 60).rounded()))
        return SessionHighlight(
            angle: .arrival,
            title: outing.activity.recordedTitle(),
            body: kitText("\(line) en \(minutes). Le détail t'attend.")
        )
    }

    // MARK: - Angles

    /// The longest, the biggest climb, the fastest: the climb first for a
    /// sport told by it, as its descriptor says.
    private static func record(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        guard let activity = benchmark.activity, let records = benchmark.records else { return nil }
        let distance = distanceRecord(benchmark, records)
        let climb = climbRecord(benchmark, records)
        let ordered = activity.benchmarks.leadingRecord == .climb ? [climb, distance] : [distance, climb]
        return (ordered + [paceRecord(benchmark)]).compactMap { $0 }.first
    }

    private static func distanceRecord(_ benchmark: SessionBenchmark, _ records: SessionBenchmark.Records) -> SessionHighlight? {
        guard let activity = benchmark.activity, records.sessions >= minimumSessions,
              let longest = records.longestKm, benchmark.outing.distanceKm - longest >= 0.1 else { return nil }
        return SessionHighlight(
            angle: .record,
            title: kitText("Ta plus longue \(activity.noun) depuis 6 mois"),
            body: kitText("\(km(benchmark.outing.distanceKm)) aujourd'hui. La précédente faisait \(km(longest)).")
        )
    }

    private static func climbRecord(_ benchmark: SessionBenchmark, _ records: SessionBenchmark.Records) -> SessionHighlight? {
        let climb = benchmark.outing.elevationMeters
        guard let activity = benchmark.activity, records.climbingSessions >= minimumSessions,
              let highest = records.highestElevationMeters,
              climb >= minimumClimbMeters, climb - highest >= 10 else { return nil }
        return SessionHighlight(
            angle: .record,
            title: activity.benchmarks.leadingRecord == .climb
                ? kitText("Ton plus gros dénivelé depuis 6 mois")
                : kitText("Ta \(activity.noun) la plus vallonnée depuis 6 mois"),
            body: kitText("\(meters(climb)) de dénivelé aujourd'hui. Le précédent record : \(meters(highest)).")
        )
    }

    private static func paceRecord(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        guard let activity = benchmark.activity, let pace = benchmark.pace, pace.sessions >= minimumSessions,
              let best = pace.best, let average = pace.average,
              seconds(pace.current) < seconds(best) else { return nil }
        return SessionHighlight(
            angle: .record,
            title: kitText("Ta \(activity.noun) la plus rapide depuis 6 mois"),
            body: kitText("\(paceFigure(pace.current)) de moyenne, \(seconds(average) - seconds(pace.current)) s de mieux que d'habitude.")
        )
    }

    private static func pace(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        guard let pace = benchmark.pace, pace.sessions >= minimumSessions,
              let average = pace.average, isBetter(pace.current, than: average) else { return nil }
        return SessionHighlight(
            angle: .pace,
            title: kitText("Plus rapide que d'habitude"),
            body: kitText("\(paceFigure(pace.current)), contre \(paceFigure(average)) en moyenne ces 6 derniers mois.")
        )
    }

    private static func climb(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        let climb = benchmark.outing.elevationMeters
        guard let records = benchmark.records, records.climbingSessions >= minimumSessions,
              let average = records.averageElevationMeters, climb >= minimumClimbMeters,
              climb >= average * (1 + minimumClimbGain), climb - average >= 20 else { return nil }
        return SessionHighlight(
            angle: .climb,
            title: kitText("Plus de dénivelé que d'habitude"),
            body: kitText("\(meters(climb)) de dénivelé, contre \(meters(average)) en moyenne ces 6 derniers mois.")
        )
    }

    private static func trend(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        guard let activity = benchmark.activity, let pace = benchmark.pace,
              pace.recentSessions >= 2, pace.earlierSessions >= minimumSessions,
              let recent = pace.recent, let earlier = pace.earlier,
              isBetter(recent, than: earlier) else { return nil }
        return SessionHighlight(
            angle: .trend,
            title: kitText("Ça progresse"),
            body: kitText("Depuis un mois, \(activity.verb) \(seconds(earlier) - seconds(recent)) s/km plus vite qu'avant.")
        )
    }

    private static func month(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        let volume = benchmark.volume
        guard volume.kmLastMonth > 0, volume.kmThisMonth > volume.kmLastMonth else { return nil }
        let (now, before, month) = (wholeKm(volume.kmThisMonth), wholeKm(volume.kmLastMonth), monthName(volume.lastMonth))
        return SessionHighlight(
            angle: .regularity,
            title: kitText("Ton mois dépasse déjà le précédent"),
            body: kitText("\(now) depuis le 1er, contre \(before) en \(month).")
        )
    }

    private static func monthClimb(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        let volume = benchmark.volume
        guard volume.climbLastMonth > 0, volume.climbThisMonth >= 100,
              volume.climbThisMonth > volume.climbLastMonth else { return nil }
        let (now, before, month) = (meters(volume.climbThisMonth), meters(volume.climbLastMonth), monthName(volume.lastMonth))
        return SessionHighlight(
            angle: .climb,
            title: kitText("Ton mois grimpe plus que le précédent"),
            body: kitText("\(now) de dénivelé depuis le 1er, contre \(before) en \(month).")
        )
    }

    private static func week(_ benchmark: SessionBenchmark) -> SessionHighlight? {
        let volume = benchmark.volume
        guard volume.outingsThisWeek >= 2 else { return nil }
        let total = durationText(minutes: volume.minutesThisWeek)
        let lastWeek = volume.minutesLastWeek
        let body = if lastWeek > 0, lastWeek < volume.minutesThisWeek {
            kitText("Déjà \(total) cette semaine, plus que toute la semaine dernière.")
        } else if lastWeek > 0, lastWeek == volume.minutesThisWeek {
            kitText("Déjà \(total) cette semaine, autant que toute la semaine dernière.")
        } else {
            kitText("Déjà \(total) cette semaine.")
        }
        let rank = ordinal(volume.outingsThisWeek)
        return SessionHighlight(angle: .regularity, title: kitText("\(rank) séance de la semaine"), body: body)
    }

    /// The outing itself: it arrived, and here is what it was.
    private static func arrival(_ benchmark: SessionBenchmark) -> SessionHighlight {
        let outing = benchmark.outing
        let minutes = durationText(minutes: Int((outing.durationSeconds / 60).rounded()))
        var figures = outing.distanceKm >= 0.05 ? kitText("\(km(outing.distanceKm)) en \(minutes)") : minutes
        if outing.elevationMeters >= 10 {
            figures += kitText(", \(meters(outing.elevationMeters)) de dénivelé")
        }
        return SessionHighlight(
            angle: .arrival,
            title: benchmark.activity?.recordedTitle() ?? kitText("Séance enregistrée"),
            body: kitText("\(figures). Le détail t'attend.")
        )
    }

    // MARK: - Figures

    /// Faster by at least `minimumPaceGain`, and by a second the text shows.
    private static func isBetter(_ pace: TimeInterval, than reference: TimeInterval) -> Bool {
        pace <= reference * (1 - minimumPaceGain) && seconds(pace) < seconds(reference)
    }

    /// Whole seconds, as the text states them: a gain is the difference of
    /// two figures the reader sees.
    private static func seconds(_ pace: TimeInterval) -> Int {
        Int(pace.rounded())
    }

    // The highlights compare kilometres, metres and seconds per kilometre
    // in their sentences (« 12 s/km plus vite »): every distance and pace of
    // theirs is metric, so one sentence never mixes two systems.

    private static func paceFigure(_ pace: TimeInterval) -> String {
        paceText(secondsPerKm: pace, roundedTo: 1, units: .metric)
    }

    private static func km(_ value: Double) -> String {
        distanceText(km: value, fractionDigits: 1, units: .metric)
    }

    private static func wholeKm(_ value: Double) -> String {
        "\(Int(value.rounded())) km"
    }

    private static func meters(_ value: Double) -> String {
        "\(Int(value.rounded()).groupedText()) m"
    }

    /// « 3ᵉ » in French, as the app always wrote it; « 3rd » elsewhere.
    private static func ordinal(_ value: Int) -> String {
        guard Locale.app.language.languageCode != .french else { return "\(value)ᵉ" }
        let formatter = NumberFormatter()
        formatter.locale = .app
        formatter.numberStyle = .ordinal
        return formatter.string(from: value as NSNumber) ?? "\(value)"
    }

    private static func monthName(_ date: Date) -> String {
        monthFormatter.string(from: date)
    }

    private static let monthFormatter = DateFormatter(template: "LLLL")
}

nonisolated extension RecordedActivity {
    /// « Sortie à vélo enregistrée », « Séance de yoga enregistrée »: built on
    /// the noun, which is feminine for every sport (`SportDescriptor.noun`),
    /// and never on the label (« Vélo », « Yoga »), which the participle would
    /// not agree with.
    func recordedTitle(locale: Locale = .app) -> String {
        let noun = kitText(sport?.descriptor.nounResource ?? "séance", locale: locale)
        return kitText("\(noun.capitalisingFirst(locale: locale)) enregistrée", locale: locale)
    }
}
