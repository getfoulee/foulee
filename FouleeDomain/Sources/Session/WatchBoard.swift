import Foundation

/// The top of the watch's « Séance » page for every sport (#1228, maquette
/// `docs/design/seance-montre`, « Chaque sport »): a header in the sport's
/// colour and the two figures that count for that sport; then the session.
///
/// **The top never repeats the session** (#299). A walk or a run alone shows
/// its pace and the kilometres at the top, the two figures read most, at the
/// top's size, and the cadence takes the kilometres' place in the session's
/// line. After a change of sport the top shows the sport's own kilometres and
/// time, and the session's line its kilometres.
nonisolated public enum WatchBoardValue: Equatable, Sendable {
    case text(String)
    /// The session's clock, drawn by the system (#458).
    case sessionClock
}

nonisolated public struct WatchBoard: Equatable, Sendable {
    /// One of the two figures at the top.
    public struct Figure: Equatable, Sendable {
        public var value: WatchBoardValue
        public var unit: String
        public var spoken: String
    }

    /// What the session block below shows.
    public enum Session: Equatable, Sendable {
        /// Duration · distance, then calories · heart rate; `distanceUnit` is
        /// « km », or « m » in a pool.
        case full(distanceUnit: String?)
        /// Duration · cadence, then calories · heart rate: a walk or a run
        /// alone, whose kilometres are at the top.
        case stepCadence(Figure)
        /// The heart rate alone: the top already says the duration and the
        /// calories (HIIT, yoga, rower, elliptical).
        case heartRateOnly
    }

    /// « MARCHE », « VÉLO · CAPTEUR », « TRIATHLON · VÉLO · 2/3 ».
    public var header: String
    /// Whether the header carries the sport's own time, after a change.
    public var showsSportClock: Bool
    public var leading: Figure
    public var trailing: Figure
    public var session: Session
}

nonisolated public extension WatchWorkoutMetrics {
    /// The board of the sport under way; `nil` for strength, which keeps its
    /// own phases (#1229).
    func board(locale: Locale = .app) -> WatchBoard? {
        guard strength == nil, activity != .strength else { return nil }
        let figures = boardFigures(locale: locale)
        return WatchBoard(
            header: boardHeader(locale: locale),
            showsSportClock: isFoot && showsActivityBreakdown,
            leading: figures.0,
            trailing: figures.1,
            session: boardSession(locale: locale)
        )
    }

    private var isFoot: Bool { activity == .walking || activity == .running }

    private func boardHeader(locale: Locale) -> String {
        if let triathlon, let stage = TriathlonStage.allCases.filter({ !$0.isTransition }).firstIndex(of: triathlon.stage) {
            return "\(SessionActivity.triathlon.label) · \(activity.label) · \(stage + 1)/3"
        }
        if activity == .cycling, power != nil {
            return "\(activity.label) · \(kitText("capteur", locale: locale))"
        }
        return activity.label
    }

    /// A walk or a run that is the outing's only sport: its kilometres are
    /// the session's.
    private var isFootAlone: Bool {
        activity == .indoorRunning || (isFoot && !showsActivityBreakdown)
    }

    private func boardSession(locale: Locale) -> WatchBoard.Session {
        switch activity {
        case _ where isFootAlone: .stepCadence(stepCadence(locale))
        case .hiit, .yoga, .rowing, .elliptical: .heartRateOnly
        case .poolSwimming: .full(distanceUnit: "m")
        default: .full(distanceUnit: activity.sport.descriptor.measuresDistance ? UnitSystem(locale: locale).distance.symbol : nil)
        }
    }

    private func boardFigures(locale: Locale) -> (WatchBoard.Figure, WatchBoard.Figure) {
        switch activity {
        case .walking, .running, .indoorRunning:
            isFootAlone ? (pace(locale), sessionKilometres(locale)) : (pace(locale), sportKilometres(locale))
        case .hiking, .trailRunning: (climb(locale), pace(locale))
        case .cycling:
            if triathlon != nil {
                (speed(locale), sportKilometres(locale))
            } else {
                (speed(locale), power != nil ? watts(locale) : climb(locale))
            }
        case .indoorCycling: (watts(locale), pedalCadence(locale))
        case .poolSwimming: (lengths(locale), swolfFigure(locale))
        case .openWaterSwimming: (pacePer100m(locale), strokeCount(locale))
        case .downhillSkiing, .snowboarding: (runCount(locale), descent(locale))
        case .crossCountrySkiing: (speed(locale), climb(locale))
        case .hiit, .yoga, .rowing, .elliptical, .strength, .triathlon: (duration(locale), calories(locale))
        }
    }
}
