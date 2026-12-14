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

    private func distanceLabel(_ meters: Double, locale: Locale) -> String {
        guard meters >= 1_000 else { return "\(Int(meters.rounded()))\u{00A0}m" }
        return (meters / 1_000).kmText(fractionDigits: meters.truncatingRemainder(dividingBy: 1_000) == 0 ? 0 : 1, locale: locale)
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
        guard let data = store.object(forKey: key(for: sport)) as? Data,
              let plan = try? JSONDecoder().decode(IntervalPlan.self, from: data),
              plan.isAllowed(for: sport.descriptor) else {
            return .standard
        }
        return plan
    }

    public static func write(_ plan: IntervalPlan, for sport: SportID, to store: SettingsKeyValueStore) {
        store.set(try? JSONEncoder().encode(plan), forKey: key(for: sport))
    }
}
