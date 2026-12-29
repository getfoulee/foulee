import Foundation

/// Plain bag describing an `HKWorkout` for the summary sheet —
/// keeps `HKWorkout` (non-`Sendable`, framework-specific) out of view code.
nonisolated public struct WorkoutSummary: Equatable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var startedAt: Date
    public var endedAt: Date
    public var durationSeconds: TimeInterval
    public var distanceKm: Double
    public var activeCalories: Int
    /// Steps for the walk. From Foulée's own metadata for walks it recorded; 0
    /// for other sources (the detail then falls back to a window query).
    /// Defaulted so existing initialisers compile.
    public var steps: Int = 0
    /// Elevation gain (metres) from `HKMetadataKeyElevationAscended` — 0 when
    /// the source didn't record it. Defaulted so existing initialisers compile.
    public var elevationMeters: Double = 0
    /// Descent (metres) from `HKMetadataKeyElevationDescended` — 0 when the
    /// source didn't record it (issue #565). Never added to the climb.
    public var descentMeters: Double = 0
    /// The runs down the slope the watch counted (#904), from Foulée's own
    /// metadata; `nil` for any other workout.
    public var runs: Int?
    /// "Foulée", "Forme", "Apple Watch", etc. — read from
    /// `HKWorkout.sourceRevision.source.name`.
    public var sourceName: String
    /// The watch or the sensor that recorded it, when Santé knows (#1221):
    /// « COROS PACE 3 », beside the app that wrote it.
    public var deviceName: String?
    /// What the session was recorded as (issue #245).
    ///
    /// Defaulted to `.other` and **not** to `.walking`, though a walk is by far
    /// the commoner case: a call site that forgets this field then shows the
    /// neutral « Séance » instead of asserting a walk that may have been a run.
    /// Issue #223 is what a silent `.walking` default costs — it stamped every
    /// session the app had ever written, permanently.
    public var activity: RecordedActivity = .other
    /// Where this workout sits in a watch outing, when the watch said so
    /// (issue #316). Read by `OutingGrouping`, which ties legs back together.
    public var outing: OutingLeg?
    /// The workouts this row stands for, oldest first, when it is an outing
    /// regrouped from several legs (issue #317). Empty for an ordinary row.
    ///
    /// Kept rather than folded away: the detail (#318) and the map (#319) show
    /// the outing leg by leg.
    public var legs: [WorkoutSummary] = []
    /// Where the row was read from. What a row may do (be deleted, be merged,
    /// show its energy, link to Santé) follows from it, never from
    /// `sourceName`, which is text for the wearer and changes with the language.
    public var origin: Origin = .otherSource

    public init(
        id: UUID,
        startedAt: Date,
        endedAt: Date,
        durationSeconds: TimeInterval,
        distanceKm: Double,
        activeCalories: Int,
        steps: Int = 0,
        elevationMeters: Double = 0,
        descentMeters: Double = 0,
        runs: Int? = nil,
        sourceName: String,
        deviceName: String? = nil,
        activity: RecordedActivity = .other,
        outing: OutingLeg? = nil,
        legs: [WorkoutSummary] = [],
        origin: Origin = .otherSource
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.distanceKm = distanceKm
        self.activeCalories = activeCalories
        self.steps = steps
        self.elevationMeters = elevationMeters
        self.descentMeters = descentMeters
        self.runs = runs
        self.sourceName = sourceName
        self.deviceName = deviceName
        self.activity = activity
        self.outing = outing
        self.legs = legs
        self.origin = origin
    }
}

nonisolated public extension WorkoutSummary {
    /// Where a row of the résumé comes from: the three cases the app tells
    /// apart.
    enum Origin: Equatable, Hashable, Sendable {
        /// A workout of Santé that Foulée wrote, on the iPhone or the watch
        /// (#1048): the only one that may be deleted from Foulée.
        case foulee
        /// A workout of Santé another app or device wrote.
        case otherSource
        /// An outing saved on the Garmin watch that Santé doesn't have yet
        /// (ADR 0009, D2): the summary the watch sent, not a workout.
        case garminPending
    }

    /// Whether « Supprimer la séance » is offered (#1048): every workout the
    /// row stands for was written by Foulée.
    var isDeletable: Bool {
        legs.isEmpty ? origin == .foulee : legs.allSatisfy { $0.origin == .foulee }
    }

    /// The workouts to delete with the row: itself, or each of its legs.
    var workoutIDs: [UUID] {
        legs.isEmpty ? [id] : legs.map(\.id)
    }
}

nonisolated public extension WorkoutSummary {
    /// Every activity the row covers, in the order they were first done.
    ///
    /// One for an ordinary row. For a regrouped outing, each sport once:
    /// walk → run → walk → run is « Marche et course », not a list of four.
    var activities: [RecordedActivity] {
        legs.isEmpty ? [activity] : legs.map(\.activity).firstOccurrences
    }

    /// The sport whose illustration stands for the row (#1415): its own, or
    /// the leg done longest in an outing that changed sport. `nil` for a
    /// sport Foulée cannot name.
    var panoramaSport: SportID? {
        let longest = legs.max { $0.durationSeconds < $1.durationSeconds }
        return (longest ?? self).activity.sport
    }

    /// Whether the row is an outing, « sortie », or a session, « séance »
    /// (#1297): one of its sports was done outdoors. A sport Foulée cannot
    /// name is a « séance ».
    var isOuting: Bool {
        activities.contains { $0.sport?.descriptor.isOuting ?? false }
    }

    /// How the row names what was done: « Course », or « Marche et course » for
    /// an outing that changed sport — « Walk and run » in English. The list is
    /// joined in `Locale.app`, the language the labels are written in.
    var activityLabel: String {
        let labels = activities.enumerated().map { index, activity in
            index == 0 ? activity.label : activity.label.lowercased(with: .app)
        }
        guard labels.count > 1 else { return labels.first ?? activity.label }
        return labels.formatted(.list(type: .and).locale(.app))
    }

    /// « Ma marche avec Foulée. », « My walk with Foulée. »: what goes with
    /// the shared picture. Built on the sport's noun, which reads inside a
    /// sentence in both languages; « Ma séance » for an outing of several
    /// sports.
    var shareMessage: String {
        let noun = activities.count == 1 ? activity.noun : kitText("séance")
        return kitText("Ma \(noun) avec Foulée.")
    }

    /// Where the row's workouts sit in their watch outing: each leg's, or
    /// the session's own. Empty for a workout the watch did not stamp.
    var outingLegs: [OutingLeg] {
        legs.isEmpty ? [outing].compactMap(\.self) : legs.compactMap(\.outing)
    }

    /// « ↑ 120 m », or `nil` when the source wrote no climb (issue #534):
    /// absent, not « ↑ 0 m », which would read as a flat outing.
    var climbText: String? {
        elevationMeters >= 1 ? "↑ \(elevationText(meters: elevationMeters))" : nil
    }

    /// The same climb as VoiceOver says it: « 120 mètres de montée », not
    /// « flèche vers le haut ».
    var climbSpokenText: String? {
        elevationMeters >= 1 ? spokenElevationText(meters: elevationMeters, .up) : nil
    }

    /// « ↓ 115 m », or `nil` when the source wrote no descent (issue #565).
    var descentText: String? {
        descentMeters >= 1 ? "↓ \(elevationText(meters: descentMeters))" : nil
    }

    /// « 115 mètres de descente », for VoiceOver.
    var descentSpokenText: String? {
        descentMeters >= 1 ? spokenElevationText(meters: descentMeters, .down) : nil
    }

    /// « COROS · COROS PACE 3 », under the figures (#1221): the app, then the
    /// device it recorded with, unless one already names the other, as
    /// « Apple Watch de Léa » does its watch. Foulée's own say Foulée alone.
    var recordedByText: String {
        guard origin == .otherSource, let deviceName, !deviceName.isEmpty else { return sourceName }
        if sourceName.localizedCaseInsensitiveContains(deviceName) { return sourceName }
        if sourceName.isEmpty || deviceName.localizedCaseInsensitiveContains(sourceName) { return deviceName }
        return "\(sourceName) · \(deviceName)"
    }

    /// « 08:00 → 08:41 » — the row, the detail and the bubbles all say it so.
    var timeRangeText: String { "\(startedAt.clockText) → \(endedAt.clockText)" }

    /// « de 08:00 à 08:41 », for VoiceOver, which reads the arrow as one.
    var timeRangeSpokenText: String { kitText("de \(startedAt.clockText) à \(endedAt.clockText)") }

    /// « 142 kcal », the row and the detail alike. A Garmin outing Santé
    /// doesn't have yet (#479) says « — kcal »: the watch doesn't send its
    /// energy, and 0 would read as a figure.
    var caloriesText: String {
        GarminPendingOutings.isPending(self) ? "— kcal" : "\(activeCalories) kcal"
    }

    /// The figure drawn next to the row: the sport's own, or the walk-and-run
    /// figure once an outing mixes them — what `ActivityGlyph.mixedCardio`
    /// stands for.
    var activityIcon: String {
        activities.count > 1 ? ActivityGlyph.mixedCardio : activity.icon
    }
}
