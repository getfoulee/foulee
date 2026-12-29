import ActivityKit
import FouleeDomain
import Foundation

/// The Live Activity of an outing, sport-aware (#732): it carries the figures
/// its sport shows, so a sport without a distance never draws « 0,00 km ».
///
/// In FouleeLiveActivityModel, linked by the app (which starts, updates and
/// ends the activity) and by the FouleeLiveActivity extension (which draws
/// it, #818). It is the only channel between the two: the extension has no
/// app group (#225).
nonisolated public struct SessionActivityAttributes: ActivityAttributes, Sendable {
    public typealias ContentState = SessionActivityState

    public var goalMinutes: Int
    /// The sport, as the app started it; `nil` for a mirrored outing, whose
    /// sport may change after the attributes — fixed for the activity's life —
    /// are written (#275).
    public var activity: SessionActivity?
    /// The figures drawn, in order. Fixed with the attributes, like the sport.
    public var metrics: [MetricID]
    public var showsElevation: Bool
    /// A ride's average speed beside its figures (#750).
    public var showsSpeed: Bool = false
    /// « Masquer les chiffres » as it stood when the outing started (#717):
    /// this extension has no app group to read it from, and the attributes
    /// are fixed for the activity's life, so a change applies to the next one.
    public var hidesFiguresWhenLocked: Bool = false
    /// The day's minutes before the outing (#1311): the ring counts down to
    /// the goal from there, as the phone's own screen does. 0 for a payload
    /// written before.
    public var minutesBefore: Int = 0
    /// Whether the activity draws « Pause » / « Reprendre » (#1317): the
    /// iPhone's own outing and an Apple Watch's, not a Garmin's, which takes
    /// no such command. False for a payload written before.
    public var offersPause: Bool = false

    /// The figures `activity`'s sport shows; for an unnamed outing, those of a
    /// walk or a run, the two it can be.
    public init(goalMinutes: Int, activity: SessionActivity?, hidesFiguresWhenLocked: Bool = false) {
        let descriptor = (activity?.sport ?? .walking).descriptor
        self.init(
            goalMinutes: goalMinutes,
            activity: activity,
            metrics: descriptor.liveMetrics,
            showsElevation: descriptor.showsElevation
        )
        showsSpeed = descriptor.speedDisplay == .speed
        self.hidesFiguresWhenLocked = hidesFiguresWhenLocked
    }

    public init(goalMinutes: Int, activity: SessionActivity?, metrics: [MetricID], showsElevation: Bool) {
        self.goalMinutes = goalMinutes
        self.activity = activity
        self.metrics = metrics
        self.showsElevation = showsElevation
    }
}

nonisolated extension SessionActivityAttributes: Codable {
    private enum CodingKeys: String, CodingKey {
        case goalMinutes, activity, metrics, showsElevation, showsSpeed, hidesFiguresWhenLocked, minutesBefore, offersPause
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(goalMinutes, forKey: .goalMinutes)
        try container.encodeIfPresent(activity, forKey: .activity)
        try container.encode(metrics.map(\.rawValue), forKey: .metrics)
        try container.encode(showsElevation, forKey: .showsElevation)
        try container.encode(showsSpeed, forKey: .showsSpeed)
        try container.encode(hidesFiguresWhenLocked, forKey: .hidesFiguresWhenLocked)
        try container.encode(minutesBefore, forKey: .minutesBefore)
        try container.encode(offersPause, forKey: .offersPause)
    }

    /// Never fails on what a later build may add: an unknown sport reads as an
    /// unnamed outing and an unknown figure is left out, so the activity stays
    /// within reach of the sweeps that end it: they find it only through
    /// `Activity<SessionActivityAttributes>.activities`, which needs its
    /// attributes rebuilt.
    /// `goalMinutes` stays required: a payload without it is corrupt, not new.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        goalMinutes = try container.decode(Int.self, forKey: .goalMinutes)
        activity = try? container.decode(SessionActivity.self, forKey: .activity)
        let raw = (try? container.decode([String].self, forKey: .metrics)) ?? []
        metrics = raw.compactMap(MetricID.init(rawValue:))
        showsElevation = (try? container.decode(Bool.self, forKey: .showsElevation)) ?? false
        showsSpeed = (try? container.decode(Bool.self, forKey: .showsSpeed)) ?? false
        hidesFiguresWhenLocked = (try? container.decode(Bool.self, forKey: .hidesFiguresWhenLocked)) ?? false
        minutesBefore = (try? container.decode(Int.self, forKey: .minutesBefore)) ?? 0
        offersPause = (try? container.decode(Bool.self, forKey: .offersPause)) ?? false
    }
}

nonisolated extension SessionActivityAttributes {
    /// Title for the Lock Screen row: « Ta marche », « Ta course · En pause »,
    /// from `SessionActivity.sessionTitle` (#222). « Ta séance » for a
    /// session the app cannot name.
    public func title(isPaused: Bool) -> String {
        isPaused ? String(localized: "\(baseTitle) · En pause") : baseTitle
    }

    /// SF Symbol for the same outing; the neutral one when it is unnamed.
    public var glyph: String {
        activity?.icon ?? ActivityGlyph.mixedCardio
    }

    private var baseTitle: String {
        activity?.sessionTitle ?? String(localized: "Ta séance")
    }
}

/// Where each figure goes, from the sport's list (#732).
nonisolated extension SessionActivityAttributes {
    /// The large figure of the expanded Dynamic Island: the distance when the
    /// sport has one, else its first figure.
    public var headlineMetric: MetricID? {
        metrics.contains(.distance) ? .distance : metrics.first
    }

    /// The cells under it: every other figure, then the goal.
    public var cellMetrics: [MetricID] {
        metrics.filter { $0 != headlineMetric }
    }

    /// The Lock Screen row: the first two figures; the distance alone for a
    /// run, whose pace takes the steps' place (#1214), for a ride, whose speed
    /// follows (#1230), and for a hike or a trail, whose climb has its own line.
    public var rowMetrics: [MetricID] {
        guard metrics.contains(.distance) else { return Array(metrics.prefix(2)) }
        return showsPace || showsSpeed || leadsWithClimb ? [.distance] : Array(metrics.prefix(2))
    }

    /// A sensor's heart rate takes the steps' place beside the distance: the
    /// three would not fit next to « Pause ».
    private func rowMetrics(beside heartRate: Int?) -> [MetricID] {
        heartRate == nil || !rowMetrics.contains(.distance) ? rowMetrics : [.distance]
    }

    /// A run tells its pace, not its steps (#1214); a trail its climb (#1230).
    public var showsPace: Bool {
        !showsSpeed && !leadsWithClimb && activity?.sport.descriptor.gait == .run
    }

    /// A hike or a trail is told by its climb (#744, #1230).
    private var leadsWithClimb: Bool {
        activity?.sport.descriptor.liveLead == .climb
    }

    /// The Lock Screen row as drawn: its figures, a run's pace, a ride's
    /// average speed once it has one (#750), and the heart rate a sensor
    /// states (#1222).
    public func rowTexts(_ state: SessionActivityState) -> [String] {
        rowMetrics(beside: state.heartRate).map(state.text(for:))
            + (showsPace ? [state.paceText ?? "—"] : [])
            + (showsSpeed ? [state.averageSpeedText].compactMap(\.self) : [])
            + [state.heartRate.map { "\($0) bpm" }].compactMap(\.self)
    }

    /// The same row for VoiceOver.
    public func rowSpokenTexts(_ state: SessionActivityState) -> [String] {
        rowMetrics(beside: state.heartRate).map(state.spokenText(for:))
            + (showsPace ? [state.spokenPaceText] : [])
            + (showsSpeed ? [state.spokenAverageSpeedText].compactMap(\.self) : [])
            + [state.heartRate.map { spokenHeartRateText($0, zone: nil) }].compactMap(\.self)
    }

    /// When the minutes goal is reached if the outing goes on (#1214): the
    /// system counts down to it between two updates, as it runs the clock.
    public func goalReachedAt(_ state: SessionActivityState) -> Date {
        state.timerBasis.addingTimeInterval(outingSecondsToGoal)
    }

    /// Whole minutes still to the goal at the last update, for a paused
    /// outing whose countdown stands still.
    public func minutesLeft(_ state: SessionActivityState) -> Int {
        max(0, Int(((outingSecondsToGoal - state.elapsed) / 60).rounded(.up)))
    }

    public func isGoalReached(_ state: SessionActivityState) -> Bool {
        goalMinutes > 0 && state.elapsed >= outingSecondsToGoal
    }

    /// The day's progress to the goal, the outing included (#1311).
    public func goalProgress(_ state: SessionActivityState) -> Double {
        guard goalMinutes > 0 else { return 0 }
        return min((TimeInterval(minutesBefore * 60) + state.elapsed) / TimeInterval(goalMinutes * 60), 1)
    }

    /// What this outing has to add to the day's minutes to reach the goal.
    private var outingSecondsToGoal: TimeInterval {
        TimeInterval(max(0, goalMinutes - minutesBefore) * 60)
    }
}

/// Pushed on outing events (start, pause, resume, new figures); the clock
/// itself runs system-side off `timerBasis`. Shared by both attributes types,
/// so its payload is the one every build has written.
nonisolated public struct SessionActivityState: Codable, Hashable, Sendable {
    /// Virtual start of the outing: now minus accumulated elapsed, recomputed
    /// on every push so `Text(timerInterval:)` keeps the clock running while
    /// the app is suspended.
    public var timerBasis: Date
    /// Set while paused; freezes the system timer via `pauseTime`.
    public var pausedAt: Date?
    public var elapsed: TimeInterval
    public var steps: Int
    public var distanceKm: Double
    /// `nil` when the source states none — a Garmin watch (ADR 0009, D7): the
    /// Lock Screen says « — » rather than a measured-looking 0. Optional, so a
    /// state written before it decodes as is.
    public var activeCalories: Int?
    /// The climb and descent so far, in metres (#576); `nil` when the source
    /// states none live. Optional, so a state written before them decodes.
    public var climbMeters: Double?
    public var descentMeters: Double?
    /// The live pace over the last few hundred metres, as the outing's screen
    /// shows it (#1211, #1214); `nil` before, or from a source without one.
    /// Optional, so a state written before it decodes.
    public var recentPaceSecondsPerKm: Double?
    /// From a sensor paired with the iPhone (#1222); `nil` without one.
    /// Optional, so a state written before it decodes.
    public var heartRate: Int?

    public init(
        timerBasis: Date,
        pausedAt: Date?,
        elapsed: TimeInterval,
        steps: Int,
        distanceKm: Double,
        activeCalories: Int? = nil,
        climbMeters: Double? = nil,
        descentMeters: Double? = nil,
        recentPaceSecondsPerKm: Double? = nil,
        heartRate: Int? = nil
    ) {
        self.timerBasis = timerBasis
        self.pausedAt = pausedAt
        self.elapsed = elapsed
        self.steps = steps
        self.distanceKm = distanceKm
        self.activeCalories = activeCalories
        self.climbMeters = climbMeters
        self.descentMeters = descentMeters
        self.recentPaceSecondsPerKm = recentPaceSecondsPerKm
        self.heartRate = heartRate
    }

    public var isPaused: Bool { pausedAt != nil }

    /// « ↑ 120 m · ↓ 115 m », or `nil` with nothing measured.
    public var elevation: Elevation? {
        guard climbMeters != nil || descentMeters != nil else { return nil }
        return Elevation(ascent: climbMeters ?? 0, descent: descentMeters ?? 0)
    }

    /// `metric` as drawn: « 5 391 pas », « 2,48 km », « 320 kcal », and
    /// « — kcal » for calories the source does not state.
    /// A ride's average speed, « 24 km/h » (#750); `nil` before 50 m.
    public var averageSpeedText: String? {
        elapsed.speedText(overKm: distanceKm)
    }

    /// A run's live pace, « 5'32" /km » (#1214); `nil` before it has one.
    public var paceText: String? {
        recentPaceSecondsPerKm.flatMap { $0.paceText(overKm: 1) }
    }

    /// The same pace without its unit, « 5'32" », for a cell whose label
    /// says it; `nil` where `paceText` is.
    public var paceFigureText: String? {
        recentPaceSecondsPerKm.flatMap { pace in
            pace.secondsPerKm(overKm: 1).map { paceFigure(secondsPerKm: $0) }
        }
    }

    /// The same pace for VoiceOver.
    public var spokenPaceText: String {
        recentPaceSecondsPerKm.map { FouleeDomain.spokenPaceText(secondsPerKm: $0) } ?? String(localized: "Allure inconnue")
    }

    /// The same speed for VoiceOver.
    public var spokenAverageSpeedText: String? {
        guard averageSpeedText != nil else { return nil }
        return spokenSpeedText(secondsPerKm: elapsed / distanceKm)
    }

    public func text(for metric: MetricID) -> String {
        switch metric {
        case .distance: distanceKm.kmText()
        case .calories: activeCalories.map { "\($0) kcal" } ?? "— kcal"
        default: value(of: metric).map(metric.formattedWithUnit) ?? "—"
        }
    }

    /// The same figure for VoiceOver (#601).
    public func spokenText(for metric: MetricID) -> String {
        guard let value = value(of: metric) else { return String(localized: "Calories indisponibles") }
        return metric.spokenText(value)
    }

    /// The bare figure of a Dynamic Island cell: « 5 391 », « 320 », « — ».
    public func valueText(for metric: MetricID) -> String {
        guard let value = value(of: metric) else { return "—" }
        return metric == .distance ? distanceKm.kmText() : metric.formatted(value)
    }

    private func value(of metric: MetricID) -> Double? {
        switch metric {
        case .steps: Double(steps)
        case .distance: distanceKm
        case .calories: activeCalories.map(Double.init)
        case .minutes: elapsed / 60
        }
    }
}
