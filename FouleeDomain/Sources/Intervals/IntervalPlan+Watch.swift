import Foundation

nonisolated public extension IntervalPlan {
    /// A first plan, before any was built: 8 × (1 min effort, 1 min easy).
    static let standard = IntervalPlan(work: .time(60), recovery: .time(60), repeats: 8)

    /// Whether the watch offers intervals for `sport` (#880): the sports that
    /// move on their own effort. A pool swim asks for its pool instead, a
    /// triathlon has its own stages, the slopes their runs.
    static func isOffered(to sport: SportDescriptor) -> Bool {
        switch sport.family {
        case .onFoot, .training, .cycling: true
        case .swimming, .multisport, .snow: false
        }
    }

    /// « 8 × 400 m »: the efforts, as a routine and the watch's picker name
    /// a plan.
    func summary(locale: Locale = .app) -> String {
        "\(repeats)\u{00A0}×\u{00A0}\(work.label(locale: locale))"
    }

    /// The number of efforts done once `progress` reached `stepIndex`.
    func effortsDone(before stepIndex: Int) -> Int {
        steps.prefix(stepIndex).filter { $0.kind == .work }.count
    }
}

nonisolated public extension IntervalPlan.Goal {
    /// The steps a goal moves by on the wrist: 15 s, 50 m.
    static let timeStep: TimeInterval = 15
    static let timeRange: ClosedRange<TimeInterval> = 15...(3 * 3_600)
    static let distanceStep: Double = 50
    static let distanceRange: ClosedRange<Double> = 50...50_000

    /// « 1 min 30 », « 400 m », « 1,5 km », « Ouvert ».
    func label(locale: Locale = .app) -> String {
        switch self {
        case .time(let seconds): shortDurationText(seconds: seconds, locale: locale)
        case .distance(let meters): distanceLabel(meters, locale: locale)
        case .open: kitText("Ouvert", locale: locale)
        }
    }

    /// In metres and kilometres in every unit system: a goal is entered in
    /// metres, and « 1 km » is not « 1 mi ».
    private func distanceLabel(_ meters: Double, locale: Locale) -> String {
        guard meters >= 1_000 else { return "\(Int(meters.rounded()))\u{00A0}m" }
        let fractionDigits = meters.truncatingRemainder(dividingBy: 1_000) == 0 ? 0 : 1
        return distanceText(km: meters / 1_000, fractionDigits: fractionDigits, units: .metric, locale: locale)
    }
}

nonisolated public extension IntervalStep.Kind {
    /// « Échauffement », « Effort », « Récup », « Retour au calme ».
    var label: String { label() }

    func label(locale: Locale = .app) -> String {
        switch self {
        case .warmUp: kitText("Échauffement", locale: locale)
        case .work: kitText("Effort", locale: locale)
        case .recovery: kitText("Récup", locale: locale)
        case .coolDown: kitText("Retour au calme", locale: locale)
        }
    }
}

/// Where the watch keeps the last plan of each sport (#880), so the next
/// session offers it first.
nonisolated public enum IntervalPlanPreference {
    public static func key(for sport: SportID) -> String {
        "preferences.intervalPlan.\(sport.rawValue)"
    }

    public static func read(for sport: SportID, from store: SettingsKeyValueStore) -> IntervalPlan {
        saved(for: sport, from: store) ?? .standard
    }

    /// The plan kept for `sport`, `nil` when none was started yet, the sport
    /// cannot run it, or a newer build wrote it.
    static func saved(for sport: SportID, from store: SettingsKeyValueStore) -> IntervalPlan? {
        guard let plan = store.decoded(IntervalPlan.self, forKey: key(for: sport)),
              plan.isReadable, plan.isAllowed(for: sport.descriptor) else {
            return nil
        }
        return plan
    }

    /// The plans kept for `activities`, in their order, `SavedIntervals.limit`
    /// at most: what « Autre sport » offers again, started in one tap.
    public static func saved(among activities: [SessionActivity], from store: SettingsKeyValueStore) -> [SavedIntervals] {
        let kept = activities.lazy.compactMap { activity -> SavedIntervals? in
            guard IntervalPlan.isOffered(to: activity.sport.descriptor) else { return nil }
            return saved(for: activity.sport, from: store).map { SavedIntervals(activity: activity, plan: $0) }
        }
        return Array(kept.prefix(SavedIntervals.limit))
    }

    public static func write(_ plan: IntervalPlan, for sport: SportID, to store: SettingsKeyValueStore) {
        store.setEncoded(plan, forKey: key(for: sport))
    }
}

/// A sport and the interval plan last started for it.
nonisolated public struct SavedIntervals: Equatable, Identifiable, Sendable {
    /// How many the picker offers: more would push the sports down.
    public static let limit = 3

    public var activity: SessionActivity
    public var plan: IntervalPlan

    public var id: SessionActivity { activity }

    public init(activity: SessionActivity, plan: IntervalPlan) {
        self.activity = activity
        self.plan = plan
    }
}
