import Foundation

/// One kilometre of an outing, and what it cost (issue #301); one mile where
/// the region counts in miles (#1672). The name says kilometre, the length
/// is `units.distance.meters`.
nonisolated public struct KilometreSplit: Equatable, Sendable, Identifiable {
    /// 1 for the first kilometre, 2 for the second — the boundary that was
    /// crossed, not an index.
    public var kilometre: Int
    /// The system the outing was cut in: a split is one of its distance
    /// unit, a kilometre or a mile.
    public var units: UnitSystem = .metric
    /// This kilometre's own time. What « temps intermédiaire » means.
    public var duration: TimeInterval
    /// The steps taken over this kilometre, interpolated at both ends like its
    /// time (issue #382).
    public var steps = 0
    /// Every sport recorded while this kilometre was run — both, when it
    /// straddles a change (issue #382).
    public var activities: Set<SessionActivity> = []
    /// Each sport's share of the kilometre, in the order they were done
    /// (#1179): its metres and its time, so each has its own pace.
    public var parts: [Part] = []

    /// One sport's stretch of a kilometre (#1179).
    public struct Part: Equatable, Sendable {
        public var activity: SessionActivity
        public var meters: Double
        public var duration: TimeInterval

        public init(activity: SessionActivity, meters: Double, duration: TimeInterval) {
            self.activity = activity
            self.meters = meters
            self.duration = duration
        }

        /// The stretch's own pace, its time over its distance.
        public var paceSecondsPerKm: TimeInterval? {
            meters > 0 ? duration / meters * 1_000 : nil
        }

        /// « 520 m · 5'32" » under the kilometre's bar (#1180), « 0.32 mi ·
        /// 8'54" » under a mile's; the distance alone when the stretch is
        /// too short for a pace.
        public func shareText(in units: UnitSystem) -> String {
            let distance = switch units.distance {
            case .kilometres: "\(Int(meters.rounded())) m"
            case .miles: distanceText(km: meters / 1_000, units: units)
            }
            guard let pace = duration.secondsPerKm(overKm: meters / 1_000) else { return distance }
            return "\(distance) · \(paceFigure(secondsPerKm: pace, units: units))"
        }

        /// `parts` scaled to fill their split exactly (#1357): its `length`
        /// in metres and `duration` between them, in proportion to what each
        /// was given. A sport can never take longer than the kilometre it was
        /// done in, whatever a late or doubled reading added. Empty stretches
        /// go.
        static func fitted(_ parts: [Part], into duration: TimeInterval, length: Double) -> [Part] {
            let kept = parts.filter { $0.meters > 0 }
            let meters = kept.reduce(0) { $0 + $1.meters }
            let time = kept.reduce(0) { $0 + $1.duration }
            guard meters > 0 else { return [] }
            return kept.map { part in
                Part(
                    activity: part.activity,
                    meters: part.meters / meters * length,
                    duration: time > 0 ? part.duration / time * duration : part.meters / meters * duration
                )
            }
        }
    }

    public init(
        kilometre: Int,
        duration: TimeInterval,
        steps: Int = 0,
        activities: Set<SessionActivity> = [],
        parts: [Part] = [],
        units: UnitSystem = .metric
    ) {
        self.units = units
        self.kilometre = kilometre
        self.duration = duration
        self.steps = steps
        self.activities = activities
        self.parts = parts
    }

    public var id: Int { kilometre }

    /// « Kilomètre 2 », « Mile 2 »: the split's name on a screen.
    public var title: String {
        units.distance.splitTitle(kilometre)
    }

    /// « Kilomètre 2 en 5 minutes et 42 secondes », « Mile 2 en … »: the
    /// split and its time as VoiceOver says them.
    public func spokenText(locale: Locale = .app) -> String {
        let time = spokenDurationText(seconds: duration, locale: locale)
        return switch units.distance {
        case .kilometres: kitText("Kilomètre \(kilometre) en \(time)", locale: locale)
        case .miles: kitText("Mile \(kilometre) en \(time)", locale: locale)
        }
    }

    /// What the watch says aloud at the kilometre (#1051): « Kilomètre 2 en
    /// 5 minutes et 42 secondes », its time being its pace. A kilometre that
    /// changed sport adds the stretch of the sport under way, at its own pace
    /// (#1179): « …, dont 520 mètres de course à 5 minutes et 32 secondes par
    /// kilomètre ». In miles: « Mile 2 en …, dont 0,3 mile de course à … par
    /// mile ».
    public var announcement: String {
        announcement(locale: .app)
    }

    /// `announcement` in `locale`'s words.
    func announcement(locale: Locale) -> String {
        let base = spokenText(locale: locale)
        guard parts.count > 1, let last = parts.last, let pace = last.paceSecondsPerKm else { return base }
        let spokenPace = spokenPaceText(secondsPerKm: pace, units: units, locale: locale)
        let share: String? = switch (last.activity, units.distance) {
        case (.running, .kilometres):
            kitText("dont \(Int(last.meters.rounded())) mètres de course à \(spokenPace)", locale: locale)
        case (.walking, .kilometres):
            kitText("dont \(Int(last.meters.rounded())) mètres de marche à \(spokenPace)", locale: locale)
        case (.running, .miles):
            kitText("dont \(spokenShare(of: last, locale)) de course à \(spokenPace)", locale: locale)
        case (.walking, .miles):
            kitText("dont \(spokenShare(of: last, locale)) de marche à \(spokenPace)", locale: locale)
        default: nil
        }
        return share.map { "\(base), \($0)" } ?? base
    }

    /// « 520 m · 5'32" marche »: one sport's stretch under the split's bar,
    /// with the sport's name. A whole phrase of the catalog for a walk and a
    /// run, the two sports a split is shared between: « 520 m · 5'32"
    /// walking » in English.
    public func shareLine(of part: Part) -> String {
        let share = part.shareText(in: units)
        return switch part.activity {
        case .walking: kitText("\(share) marche")
        case .running: kitText("\(share) course")
        default: "\(share) \(part.activity.label.lowercased(with: .app))"
        }
    }

    /// « 520 mètres de marche à 5 minutes et 32 secondes par kilomètre »: the
    /// same stretch as VoiceOver says it, the unit in words (« m » is read
    /// as a letter) and the pace after it when the stretch has one.
    public func spokenShareLine(of part: Part, locale: Locale = .app) -> String {
        let stretch = switch (part.activity, units.distance) {
        case (.walking, .kilometres): kitText("\(Int(part.meters.rounded())) mètres de marche", locale: locale)
        case (.running, .kilometres): kitText("\(Int(part.meters.rounded())) mètres de course", locale: locale)
        case (.walking, .miles): kitText("\(spokenShare(of: part, locale)) de marche", locale: locale)
        case (.running, .miles): kitText("\(spokenShare(of: part, locale)) de course", locale: locale)
        default: "\(spokenShare(of: part, locale)) \(part.activity.label.lowercased(with: locale))"
        }
        // The pace where the written line has one: not under 50 m.
        guard let pace = part.duration.secondsPerKm(overKm: part.meters / 1_000) else { return stretch }
        return kitText("\(stretch) à \(spokenPaceText(secondsPerKm: pace, units: units, locale: locale))", locale: locale)
    }

    /// « 0,3 mile »: a stretch of a mile, in the words of the distance.
    private func spokenShare(of part: Part, _ locale: Locale) -> String {
        spokenDistanceText(km: part.meters / 1_000, units: units, locale: locale)
    }

    /// « Course », « Marche », or « Marche et course » for a kilometre that
    /// changed sport on the way.
    public var activityText: String {
        switch activities.count {
        case 0: ""
        case 1: activities.first?.label ?? ""
        default: kitText("Marche et course")
        }
    }

    /// The sport's figure, or `nil` for a mixed kilometre.
    public var activity: SessionActivity? { activities.count == 1 ? activities.first : nil }
}

/// Notes each kilometre as the outing's distance grows past it (issue #301).
///
/// **It belongs to the outing, never to a leg.** `splitLeg` resets everything
/// the leg carries, and a kilometre routinely spans a change of sport — kept on
/// the leg, this would restart at « km 1 » every time the wearer broke into a
/// run, and no kilometre that straddled a boundary would ever be recorded.
///
/// A pure value, driven by the caller's clock: every rule below is arithmetic
/// over the two numbers `applyOutingTotals` already computes.
///
/// **An outing picked up after the app died resumes** (#1577): the readings
/// before it are lost, so the kilometres already behind its first reading
/// count as crossed and are never timed. The kilometre under way is timed
/// from an estimate of its start, the outing's average pace up to that
/// reading; the ones after it are measured like any other.
nonisolated public struct SplitRecorder: Equatable, Sendable {
    public private(set) var splits: [KilometreSplit] = []
    /// One reading of the outing's counters.
    private struct Reading: Equatable, Sendable {
        var distanceMeters: Double
        var elapsed: TimeInterval
        var steps: Int
    }

    /// The last reading, kept to interpolate across the boundary.
    private var previous: Reading?
    /// When the last recorded kilometre was reached — the base of the next
    /// one's duration.
    private var lastBoundaryElapsed: TimeInterval = 0
    /// The step count at that same instant (issue #382).
    private var lastBoundarySteps: Double = 0
    /// The sports seen since that boundary.
    private var activitiesSinceBoundary: Set<SessionActivity> = []
    /// Each sport's stretch since that boundary (#1179).
    private var partsSinceBoundary: [KilometreSplit.Part] = []
    /// How far the stretches reach: a distance that dips and climbs again is
    /// never shared out twice.
    private var sharedUpTo: Double = 0
    /// The sport of the last reading, for a reading that names none.
    private var lastActivity: SessionActivity?
    /// The stretches as they stood before the last reading, to take it back
    /// when the next one shows its clock ran ahead (#1357).
    private var beforeLast: Rewind?
    /// The kilometres behind the outing: the recorded ones, and those a
    /// resumed recorder found already run (#1577). The next boundary's rank.
    private var crossed = 0
    /// The system the outing is cut in, and the length of one split: a
    /// kilometre, or a mile where the region counts in miles.
    public let units: UnitSystem
    private var length: Double { units.distance.meters }
    /// Whether the recorder still waits for the reading it resumes from.
    public private(set) var isResuming: Bool

    private struct Rewind: Equatable, Sendable {
        var reading: Reading
        var parts: [KilometreSplit.Part]
        var sharedUpTo: Double
        var splitCount: Int
    }

    /// `resuming` for an outing whose earlier readings are lost: its first
    /// reading says where the outing stands, and crosses nothing. `units` is
    /// the region's on the device that records.
    public init(resuming: Bool = false, units: UnitSystem = .current) {
        isResuming = resuming
        self.units = units
    }

    public static func == (lhs: SplitRecorder, rhs: SplitRecorder) -> Bool {
        lhs.splits == rhs.splits && lhs.lastBoundaryElapsed == rhs.lastBoundaryElapsed
    }

    /// Take the outing's cumulative distance and elapsed time.
    ///
    /// Deliveries are far apart compared to a stride, so a boundary is almost
    /// never crossed exactly on a reading. **Interpolating is not polish**: a
    /// kilometre marked at the next delivery carries that delivery's lateness
    /// into its duration, and the error lands on two kilometres at once — one
    /// too long, the next too short.
    ///
    /// `steps` and `activity` are what the outing has counted and what it is
    /// doing at this reading (issue #382): a kilometre's steps come from the
    /// same interpolation as its time, and its sport is every sport seen
    /// between its two boundaries.
    public mutating func record(
        distanceMeters: Double,
        elapsed: TimeInterval,
        steps: Int = 0,
        activity: SessionActivity? = nil
    ) {
        defer { previous = Reading(distanceMeters: distanceMeters, elapsed: elapsed, steps: steps) }
        if let activity { activitiesSinceBoundary.insert(activity) }
        let stretchActivity = activity ?? lastActivity
        if let activity { lastActivity = activity }
        if isResuming { resume(distanceMeters: distanceMeters, elapsed: elapsed, steps: steps) }
        guard let previous = rewound(to: elapsed) else { return }
        beforeLast = Rewind(reading: previous, parts: partsSinceBoundary, sharedUpTo: sharedUpTo, splitCount: splits.count)
        let covered = distanceMeters - previous.distanceMeters
        let took = elapsed - previous.elapsed
        // A distance revised downwards, or a clock that did not move. Neither
        // is a kilometre.
        guard covered > 0, took > 0 else { return }

        // The count of kilometres crossed *is* the high-water mark: a distance
        // that dips and climbs again cannot re-cross a boundary already noted.
        let stepped = Double(steps - previous.steps)
        while distanceMeters >= Double(crossed + 1) * length {
            let boundary = Double(crossed + 1) * length
            let fraction = (boundary - previous.distanceMeters) / covered
            let reached = previous.elapsed + fraction * took
            let stepsAtBoundary = Double(previous.steps) + fraction * stepped
            share(previous, covered: covered, took: took, upTo: boundary, as: stretchActivity)
            splits.append(
                KilometreSplit(
                    kilometre: crossed + 1,
                    duration: reached - lastBoundaryElapsed,
                    steps: max(Int((stepsAtBoundary - lastBoundarySteps).rounded()), 0),
                    activities: activitiesSinceBoundary,
                    parts: KilometreSplit.Part.fitted(partsSinceBoundary, into: reached - lastBoundaryElapsed, length: length),
                    units: units
                )
            )
            crossed += 1
            partsSinceBoundary = []
            lastBoundaryElapsed = reached
            lastBoundarySteps = stepsAtBoundary
            // The reading that crossed the line is already in the next one.
            activitiesSinceBoundary = activity.map { [$0] } ?? []
        }
        share(previous, covered: covered, took: took, upTo: distanceMeters, as: stretchActivity)
    }

    /// Starts from the outing as its first reading finds it (#1577): the whole
    /// kilometres behind it are crossed, and the last of their boundaries is
    /// dated at the outing's average pace, its steps shared out the same way.
    private mutating func resume(distanceMeters: Double, elapsed: TimeInterval, steps: Int) {
        isResuming = false
        guard distanceMeters >= length else { return }
        crossed = Int(distanceMeters / length)
        let behind = Double(crossed) * length / distanceMeters
        lastBoundaryElapsed = elapsed * behind
        lastBoundarySteps = Double(steps) * behind
    }

    /// The reading to measure this one from. A clock that steps back shows the
    /// last reading's ran ahead — the outing counted a leg twice while the
    /// sport changed (#1357) — so its stretch is taken back and this reading
    /// is measured from the one before. Not once a kilometre was noted on it.
    private mutating func rewound(to elapsed: TimeInterval) -> Reading? {
        guard let previous, elapsed < previous.elapsed, let rewind = beforeLast,
              rewind.splitCount == splits.count, elapsed >= rewind.reading.elapsed
        else { return previous }
        partsSinceBoundary = rewind.parts
        sharedUpTo = rewind.sharedUpTo
        return rewind.reading
    }

    /// Gives `activity` the stretch of this reading from where the stretches
    /// reach up to `end`, its time interpolated like the kilometre's (#1179).
    private mutating func share(
        _ previous: Reading,
        covered: Double,
        took: TimeInterval,
        upTo end: Double,
        as activity: SessionActivity?
    ) {
        let start = max(sharedUpTo, previous.distanceMeters)
        guard end > start else { return }
        sharedUpTo = end
        guard let activity else { return }
        let meters = end - start
        let duration = meters / covered * took
        if let last = partsSinceBoundary.last, last.activity == activity {
            partsSinceBoundary[partsSinceBoundary.count - 1].meters += meters
            partsSinceBoundary[partsSinceBoundary.count - 1].duration += duration
        } else {
            partsSinceBoundary.append(KilometreSplit.Part(activity: activity, meters: meters, duration: duration))
        }
    }
}
