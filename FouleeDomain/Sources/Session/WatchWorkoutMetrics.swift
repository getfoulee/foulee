import Foundation

/// Live snapshot from `HKLiveWorkoutBuilder` — the view binds against
/// this. Heart rate is `nil` until the first sensor reading lands.
nonisolated public struct WatchWorkoutMetrics: Equatable, Sendable {
    public var elapsed: TimeInterval
    public var steps: Int
    public var distanceMeters: Double
    public var activeCalories: Int
    public var heartRate: Int?
    /// The live heart-rate zone (#1057), `nil` before watchOS 27 or a zone.
    public var heartRateZone: Int?
    /// The heart rate of the last three minutes, for the curve (#1178).
    public var heartRateTrace: [HeartRateReading] = []
    /// The zones' bounds of the session (#1178), empty before watchOS 27 or
    /// HealthKit's first zone update.
    public var heartRateZoneBands: [HeartRateZones.Zone] = []
    /// A bike sensor's last power in watts and cadence in turns a minute
    /// (#749), `nil` without one.
    public var power: Int?
    public var cadence: Int?
    /// A swim's pool and arm strokes (#751); `nil` and 0 otherwise.
    public var pool: PoolLength?
    public var strokes = 0

    /// The lengths swum, counted from the distance HealthKit adds at each.
    public var laps: Int { pool?.laps(over: distanceMeters) ?? 0 }

    /// The seconds and strokes a length takes, added; `nil` before one.
    public var swolf: Int? { FouleeDomain.swolf(duration: elapsed, strokes: strokes, laps: laps) }
    /// The outing's climb so far, in metres (issue #535); 0 without a
    /// barometer.
    public var climbMeters: Double = 0
    /// Its descent, measured the same way (issue #565).
    public var descentMeters: Double = 0
    /// The runs down the slope (#755); `nil` for a sport without them.
    public var runs: Int?

    /// Both, as one value (issue #535).
    public var elevation: Elevation { Elevation(ascent: climbMeters, descent: descentMeters) }
    /// Virtual start of the session: the instant `elapsed` would have been zero
    /// (issue #266).
    ///
    /// `nil` when there is no clock to run — the zero state, and the seeded
    /// capture session, whose board must stay byte-identical between runs.
    ///
    /// Same construction as the Live Activity's `timerBasis`, and for the same
    /// reason: a *duration* pushed from the store is frozen between two
    /// deliveries from HealthKit, while a *date* lets any clock derive the
    /// current value on its own. Recomputed on every ingest, so HealthKit's own
    /// `elapsedTime` — which knows about paused stretches — keeps correcting
    /// any drift.
    public var timerBasis: Date?
    /// What the watch says the wearer is doing right now (issue #250).
    ///
    /// Comes from the detection, not from HealthKit's segment list: the two
    /// agree in normal running, and when they do not it is because a
    /// `beginNewActivity` did not take — in which case naming the sport from
    /// the decision and the numbers from the recording makes the disagreement
    /// visible on screen (« Course » next to zeros) instead of hiding it.
    public var activity: SessionActivity = .walking
    /// Everything measured while doing `activity`, since the session started —
    /// not since the last switch. See `WatchActivityTotals`.
    public var activityTotals: WatchActivityTotals = .zero
    /// « Garder » or « Détection auto » in Contrôles (#1329); `nil` for a
    /// sport that never switches by itself.
    public var gaitDetection: GaitDetection?
    /// A triathlon's stage and when it began (#754).
    public var triathlon: TriathlonProgress?
    /// A strength session's sets and rest (#876); `nil` for any other sport.
    public var strength: StrengthStatus?
    /// The interval plan under way (#880); `nil` without one.
    public var intervals: IntervalStatus?
    /// The live pace in seconds a kilometre, already quantised, or `nil` when
    /// there is nothing honest to say (issue #300).
    ///
    /// Carried on the snapshot rather than pulled from the store by the view,
    /// so the screen stays a function of one value — and so the withholding
    /// rules can be asserted without a session.
    public var recentPaceSecondsPerKm: TimeInterval?
    /// `recentPaceSecondsPerKm` is the outing's average, not a live figure:
    /// the iPhone's session seen on the wrist, whose state carries no live
    /// pace. The board says « moy. » rather than pass it off as live.
    public var paceIsAverage = false
    /// Each kilometre of the outing and what it cost (issue #301). Empty until
    /// the first is crossed.
    public var splits: [KilometreSplit] = []

    /// The kilometres the alert announces (#1020): only those run at a pace,
    /// on foot. A ride, a swim or a day on skis is not told in kilometres
    /// over the whole screen, and a kilometre ridden before a triathlon's run
    /// is never announced when the run starts.
    public var announcedSplits: [KilometreSplit] {
        splits.filter { split in
            !split.activities.isEmpty && split.activities.allSatisfy { $0.sport.descriptor.speedDisplay == .pace }
        }
    }
    /// The outing is paused: the clock stands still and « Reprendre » takes
    /// the place of « Pause » (issue #384).
    public var isPaused = false
    /// Every leg of the outing, oldest first (issue #265).
    ///
    /// A change of sport ends one `HKWorkout` and opens another, so an outing
    /// is a list rather than a single record. The summary reads it to give each
    /// sport its own figures beside the totals.
    public var legs: [WatchWorkoutSegment] = []

    /// Whether the outing has a « Plan » page (#1021): once a sport that
    /// follows a route has been done in it. Never for strength, a pool or
    /// yoga, and, since legs are only ever added, never taken away under a
    /// reader standing on it.
    public var showsRoute: Bool {
        activity.sport.descriptor.tracksRoute || legs.contains { $0.activity.sport.descriptor.tracksRoute }
    }

    public init(elapsed: TimeInterval, steps: Int, distanceMeters: Double, activeCalories: Int, heartRate: Int? = nil) {
        self.elapsed = elapsed
        self.steps = steps
        self.distanceMeters = distanceMeters
        self.activeCalories = activeCalories
        self.heartRate = heartRate
    }

    public static let zero = WatchWorkoutMetrics(
        elapsed: 0,
        steps: 0,
        distanceMeters: 0,
        activeCalories: 0,
        heartRate: nil
    )

    /// The empty state of a session of `activity`. Distinct from `zero`, which
    /// has to name *some* activity and names the commoner one: a run opened at
    /// `zero` would read « Marche » for the second before the first metrics
    /// land.
    ///
    /// A swim counts its lengths in `pool`, the standard one when none was
    /// chosen (#751); any other sport has no pool.
    /// A strength session shows its first set at once (#876).
    public static func empty(
        for activity: SessionActivity,
        pool: PoolLength? = nil,
        strength: StrengthStatus? = nil
    ) -> WatchWorkoutMetrics {
        var metrics = zero
        metrics.activity = activity
        metrics.strength = strength
        if activity.sport.descriptor.countsPoolLengths { metrics.pool = pool ?? .standard }
        return metrics
    }

    public var distanceKm: Double { distanceMeters / 1_000 }

    /// The outing's average heart rate (#1022): each ended leg's average,
    /// weighted by its active time. `nil` without a reading.
    public var averageHeartRate: Int? {
        let measured = legs.compactMap { leg in
            leg.averageHeartRate.map { (rate: $0, seconds: leg.elapsed(at: leg.end ?? leg.start)) }
        }
        let seconds = measured.reduce(0) { $0 + $1.seconds }
        guard seconds > 0 else { return nil }
        return Int((measured.reduce(0) { $0 + $1.rate * $1.seconds } / seconds).rounded())
    }

    /// The outing's average pace, for a sport told by its pace (#1022):
    /// « 6'10"/km ».
    public var averagePaceText: String? {
        guard activity.sport.descriptor.speedDisplay == .pace else { return nil }
        return elapsed.paceText(overKm: distanceKm)
    }

    /// Each sport of the outing with its own figures, oldest first — empty when
    /// there is nothing to break down (issue #265).
    ///
    /// Empty for a single-sport outing **on purpose**: the totals above already
    /// say everything, and a lone « Marche 18:24 » under an 18:24 clock is a
    /// line that repeats itself. It appears exactly when the outing changed
    /// sport, which is when it has something to add.
    public var perSport: [WatchSportSummary] {
        let sports = Set(legs.map(\.activity))
        guard sports.count > 1 else { return [] }
        return SessionActivity.allCases.compactMap { activity in
            guard sports.contains(activity) else { return nil }
            // Every leg is closed by the time a summary is shown, so the clock
            // passed here changes nothing.
            return WatchSportSummary(
                activity: activity,
                totals: WatchActivityTotals.of(activity, in: legs, at: .distantPast)
            )
        }
    }

    /// How long the session has been running, read at `date`.
    ///
    /// This is what the live screen must draw. `elapsed` alone is a snapshot
    /// written when HealthKit delivered a batch: the screen wrapped it in a
    /// `TimelineView` that rebuilt every second and redrew **the same frozen
    /// number** — the clock advanced in jerks, at HealthKit's pace, and the
    /// file's own comment claimed the opposite (issue #266).
    ///
    /// Falls back to the pushed snapshot when there is no basis, which is the
    /// finished session and the seeded capture — both of which want a value
    /// that does not move.
    public func elapsed(at date: Date) -> TimeInterval {
        guard let timerBasis else { return elapsed }
        return max(0, date.timeIntervalSince(timerBasis))
    }

    /// What the session clock shows (issue #458): a clock the system runs from
    /// the basis, or a duration that does not move — paused, finished, or the
    /// seeded capture.
    public enum ClockReading: Equatable {
        case running(since: Date)
        case stopped(TimeInterval)
    }

    public var clockReading: ClockReading {
        timerBasis.map { .running(since: $0) } ?? .stopped(elapsed)
    }

    /// How far a running clock may count: a day, like the Live Activity's.
    /// No outing comes near it, and the range has to end somewhere.
    public static let clockSpan: TimeInterval = 86_400

    /// « Course · 7'37"/km » — the sport being done and how fast, right now.
    /// Just « Course » when there is no pace to state (issue #300).
    ///
    /// **The pace took the place of this sport's elapsed time**, and only one
    /// of them fits: three parts on this line wrap on a 40 mm, and the capture
    /// sentinel said so rather than letting it ship. The elapsed lost, because
    /// « depuis combien de temps je cours ? » is answered one swipe away on the
    /// legs page — with a pace per leg besides — while « à quelle allure je
    /// vais ? » is answered nowhere else at all.
    ///
    /// The clock is dropped rather than shown at zero, and the counters below
    /// it disappear for the same reason: since issue #256 nothing segments the
    /// session, so there is genuinely nothing to total. « Course · 00:00 » next
    /// to three zeros reads as a broken counter; « Course » alone reads as what
    /// it is — the sport, named, with no figures claimed.
    /// « 5'25"/km ».
    /// « 24 km/h » for a ride instead (#749).
    public var recentPace: String? {
        recentPaceSecondsPerKm.map { pace in
            switch activity.sport.descriptor.speedDisplay {
            case .speed: speedText(secondsPerKm: pace)
            case .per100m: pacePer100mText(secondsPerKm: pace)
            case .pace, .none: paceText(secondsPerKm: pace, roundedTo: 1)
            }
        }
    }

    /// The pace tile's figure, its unit on the label below: « 5'25" »
    /// (#1019).
    public var recentPaceFigure: String? {
        recentPaceSecondsPerKm.map { paceText(secondsPerKm: $0, roundedTo: 1).replacingOccurrences(of: "/km", with: "") }
    }

    /// `recentPace` as VoiceOver says it.
    private var spokenRecentPace: String? {
        recentPaceSecondsPerKm.map { pace in
            switch activity.sport.descriptor.speedDisplay {
            case .speed: spokenSpeedText(secondsPerKm: pace)
            case .per100m: spokenPacePer100mText(secondsPerKm: pace)
            case .pace, .none: spokenPaceText(secondsPerKm: pace)
            }
        }
    }

    public var activityHeadlineText: String {
        guard let recentPace else { return activity.label }
        return "\(activity.label) · \(recentPace)"
    }

    /// Whether the current sport's own totals say anything the clock and the
    /// tiles do not (issue #299).
    ///
    /// **Not merely « has HealthKit measured something ».** On a sortie that
    /// has not changed sport there is one leg, so this sport's totals *are* the
    /// outing's totals — « Course · 18:24 » under an 18:24 clock, and three
    /// counters repeating the four tiles above them. The same figures twice.
    ///
    /// Same rule as `perSport`, and for the same reason: the block appears when
    /// it has something to add, which is once the outing has been split.
    ///
    /// It also buys back the height that let the page overflow a 40 mm. That is
    /// a consequence, not the reason — but it is how the defect was found, once
    /// the capture seed stopped photographing a page shorter than the app.
    public var showsActivityBreakdown: Bool { legs.count > 1 && activityTotals != .zero }

    /// One sentence naming the current activity and its running totals, for
    /// VoiceOver (issue #250).
    ///
    /// Six values read out one by one say nothing about which activity they
    /// belong to, and « quel sport la montre a-t-elle compris ? » is exactly
    /// the question this block exists to answer — the answer must not be
    /// available only to people who can see the figure.
    ///
    /// Here rather than in the view so it is a pure function of the metrics,
    /// and so the wording is asserted rather than eyeballed.
    ///
    /// In words (issue #600): the live pace the line shows, and durations,
    /// distances and energy as VoiceOver should say them — « 12:04 » alone
    /// is read as a time of day, « kcal » letter by letter.
    public var activitySummaryText: String {
        var figures: [String] = []
        if let spokenRecentPace { figures.append(spokenRecentPace) }
        if showsActivityBreakdown {
            let totals = activityTotals
            figures += [
                spokenDurationText(seconds: totals.elapsed),
                MetricID.steps.spokenText(Double(totals.steps)),
                MetricID.distance.spokenText(totals.distanceKm),
                MetricID.calories.spokenText(Double(totals.activeCalories))
            ]
        }
        guard !figures.isEmpty else { return activity.label }
        return kitText("\(activity.label) : \(figures.joined(separator: ", "))")
    }
}

nonisolated extension WatchWorkoutMetrics {
    /// These figures, as the phone will read them (issue #278).
    ///
    /// Built from the metrics alone — no store state — so what the wrist sends
    /// is a pure function of what the wrist shows, and can be asserted without
    /// a session.
    ///
    /// `outingStartedAt` comes from `timerBasis`, which is already the instant
    /// the outing's clock would have read zero. Falling back to `now - elapsed`
    /// covers the finished session, where the basis is deliberately cleared so
    /// the recap stops counting.
    public func snapshot(at now: Date, isEnded: Bool) -> SessionSnapshot {
        SessionSnapshot(
            sentAt: now,
            outingStartedAt: timerBasis ?? now.addingTimeInterval(-elapsed(at: now)),
            activity: activity,
            // Over wins over paused: an outing stopped during a pause is over.
            phase: isEnded ? .ended : isPaused ? .paused : .active,
            steps: steps,
            distanceMeters: distanceMeters,
            activeCalories: activeCalories,
            heartRate: heartRate,
            heartRateZone: heartRateZone,
            climbMeters: climbMeters,
            descentMeters: descentMeters
        )
    }
}

/// One sport's share of an outing, as the summary states it (issue #265).
nonisolated public struct WatchSportSummary: Equatable, Sendable, Identifiable {
    public var activity: SessionActivity
    public var totals: WatchActivityTotals

    public var id: SessionActivity { activity }

    /// « Marche · 12:04 · 1,2 km · 12'04"/km » (issue #297).
    ///
    /// **The pace of a whole stretch is the honest one.** Over a sortie the
    /// relative error of a wrist-estimated distance averages out and the
    /// duration is exact — which is why this line gets a pace while a live
    /// counter has to earn one (issue #300).
    ///
    /// Built rather than interpolated, because `paceText` says nothing under
    /// 50 m: a stretch too short to divide ends after its distance instead of
    /// carrying an empty separator.
    ///
    /// A plain `String`, and the figure is drawn beside it rather than
    /// interpolated into it. Interpolating a SwiftUI `Image` only works inside
    /// a **single** text literal: concatenate with `+` and it becomes a
    /// `String`, so the image renders as
    /// `SwiftUI.Image(SwiftUI.ImageProviderBox<…>)` — which is exactly what the
    /// first capture of this screen showed.
    public var text: String {
        var parts = [
            activity.label,
            totals.elapsed.walkClockText,
            totals.distanceKm.kmText(fractionDigits: 1)
        ]
        // A ride's speed, a walk's or a run's pace (#749), a swim's per
        // 100 m, as the iPhone's detail writes them (#904).
        let pace: String? = switch activity.sport.descriptor.summarySpeedDisplay {
        case .speed: totals.elapsed.speedText(overKm: totals.distanceKm)
        case .per100m: totals.elapsed.paceText(overKm: totals.distanceKm)
            .map { _ in pacePer100mText(secondsPerKm: totals.elapsed / totals.distanceKm) }
        case .pace, .none: totals.elapsed.paceText(overKm: totals.distanceKm)
        }
        if let pace { parts.append(pace) }
        if let cadence = cadenceText(steps: totals.steps, over: totals.elapsed) {
            parts.append(cadence)
        }
        return parts.joined(separator: " · ")
    }

    /// `text` as VoiceOver says it (issue #600).
    public var spokenText: String {
        let line = spokenStretchText(
            duration: totals.elapsed,
            distanceKm: totals.distanceKm,
            cadence: spokenCadenceText(steps: totals.steps, over: totals.elapsed)
        )
        return "\(activity.label), \(line)"
    }
}
