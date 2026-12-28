import Dependencies
import FouleeDomain
import Foundation
import Observation

/// Loads the Bilan (issues #344, #350, #363, #444, #445): the recap of the
/// week and the month in progress, their outings day by day, and — for the
/// screen that pages back — every period of the last twelve months, with the
/// streak and the year's totals.
///
/// One read of Santé covers it all: the series reach back to the start of the
/// earliest period compared. Paging reads nothing more; each period is worked
/// out from that one read when its page is turned to (`prepare(_:)`), and the
/// screen only looks it up (`content(for:)`).
@Observable
final class RecapStore {
    /// The home's (#914): kept for the process, so the Bilan can open on what
    /// it already read. Filled by `TodayStore`'s pass and by nothing else
    /// (`refreshHome`).
    static let home = RecapStore()
    /// The Bilan's (#914): kept between openings, so a second one shows the
    /// last read at once and refreshes it underneath, with no indicator. A
    /// session changed through one of the two is read again by the other.
    static let bilan = RecapStore(sharingSessionsWith: home)

    private(set) var recaps: [RecapPeriod.Kind: Recap] = [:]
    /// Each period's days with their outings, in the order of its recap's days.
    private(set) var outings: [RecapPeriod.Kind: [OutingDay]] = [:]

    /// The latest outing of the month so far (#913), the one most often
    /// looked at again: the home's « Dernière sortie » (#1208). While the
    /// month has none yet, the latest of the month before, which every read
    /// covers (`daysBack(covering:from:)`).
    private(set) var lastOuting: WorkoutSummary?
    /// The session the iPhone just recorded, as Santé will hold it: its
    /// detail opens on it at once, before any read has it.
    private(set) var recordedSession: WorkoutSummary?
    /// The month's sessions so far: whether one was recorded today tells the
    /// home's « Sortie terminée » from « Objectif atteint » (#1305).
    var monthWorkouts: [WorkoutSummary] {
        outings[.month]?.flatMap(\.workouts) ?? []
    }
    /// Each period's water (issue #356); empty while hydration is off, or when
    /// the water could not be read — the recap stands without it.
    private(set) var water: [RecapPeriod.Kind: RecapWater] = [:]
    /// The streak, its record and the year behind them (issue #445); only
    /// read with the history.
    private(set) var streak: StreakSummary?
    private(set) var isLoading = false
    private(set) var lastError: FailureNotice?

    /// What the last read returned, kept to work out any period on demand.
    private var source: Source?
    /// What the last read was asked for, so a merge reads the same again.
    @ObservationIgnored private var lastRequest: Request?
    /// The periods worked out from the last read: those in progress, and the
    /// pages turned to. Paging back and forth recomputes nothing.
    private var contents: [RecapPeriod: RecapPeriodContent] = [:]
    /// The page last turned to for each kind: a read works it out again, so
    /// the page on screen keeps its figures.
    @ObservationIgnored private var pages: [RecapPeriod.Kind: RecapPeriod] = [:]
    /// Counts the reads started: only the latest one is kept, so a read that
    /// began before a merge never lands over the one that follows it.
    @ObservationIgnored private var generation = 0
    /// The store that shows the same sessions (`sessionsChanged()`).
    @ObservationIgnored private weak var sibling: RecapStore?
    /// The pass that fills this store, when it does not read by itself: the
    /// home's, which `TodayStore` sets. Told whether to read everything.
    @ObservationIgnored var passReader: ((_ everything: Bool) async -> Void)?
    /// Whether a whole read of the home was asked for and none has landed
    /// since: a pass that overtakes it then reads everything too, or a
    /// session deleted further back than its two days would stay.
    @ObservationIgnored private var owesWholeRead = false

    @ObservationIgnored
    @Dependency(\.healthMetrics) private var healthMetrics

    @ObservationIgnored
    @Dependency(\.healthWorkouts) private var healthWorkouts

    @ObservationIgnored
    @Dependency(\.healthWater) private var healthWater

    @ObservationIgnored
    @Dependency(\.date) private var date

    @ObservationIgnored
    @Dependency(\.outingMerges) private var outingMerges

    init() {}

    /// A store whose sessions are also `other`'s: each reads again when the
    /// other deletes, merges or separates one.
    init(sharingSessionsWith other: RecapStore) {
        sibling = other
        other.sibling = self
    }

    /// `waterGoalML` is the hydration goal, `nil` while hydration is off.
    ///
    /// `withHistory` reaches back `RecapPeriod.historyMonths` for the screen
    /// that pages (issue #444), and at least `StreakCalculator.historyWindowDays`
    /// so its record is the home's (issue #445); the home's card only needs the
    /// periods in progress, and reads no further.
    func load(
        goalMinutes: Int, activeDays: Set<Weekday>, pauses: [StreakPause] = [], waterGoalML: Int? = nil, withHistory: Bool = false
    ) async {
        lastRequest = Request(
            goalMinutes: goalMinutes, activeDays: activeDays, pauses: pauses, waterGoalML: waterGoalML, withHistory: withHistory
        )
        generation += 1
        let read = generation
        isLoading = true
        defer { if read == generation { isLoading = false } }
        let now = date.now
        let periods = RecapPeriod.Kind.allCases.map { RecapPeriod.current($0, at: now) }
        let reach = withHistory ? periods + RecapPeriod.Kind.allCases.map { RecapPeriod.earliest($0, at: now) } : periods
        let covered = Self.daysBack(covering: reach, from: now)
        let daysBack = withHistory ? max(covered, StreakCalculator.historyWindowDays) : covered
        // Alongside the recap's own read, and never in its way.
        async let waterSeries = Self.readWater(from: healthWater, daysBack: daysBack, isEnabled: waterGoalML != nil)
        // Where a history opened only in part begins (#1055).
        async let readsFrom = withHistory ? healthMetrics.historyStart() : nil
        do {
            var inputs = try await Self.readInputs(metrics: healthMetrics, workouts: healthWorkouts, daysBack: daysBack)
            // A ride, a swim or a day on the slopes seen for the first time
            // asks to read its distance (#757), then reads again behind it.
            let sports = Set(inputs.workouts.flatMap(\.activities).compactMap(\.sport))
            if (try? await healthMetrics.requestSportAuthorization(sports)) == true {
                inputs = try await Self.readInputs(metrics: healthMetrics, workouts: healthWorkouts, daysBack: daysBack)
            }
            let series = await waterSeries
            let historyStart = await readsFrom
            let source = Source(
                inputs: inputs,
                water: waterGoalML.flatMap { goal in series.map { ($0, goal) } },
                goalMinutes: goalMinutes,
                activeDays: activeDays,
                pauses: pauses
            )
            let streak = withHistory ? await Self.streak(source, today: now, readsFrom: historyStart) : nil
            guard read == generation else { return }
            keep(source, periods: periods)
            self.streak = streak
            lastError = nil
        } catch {
            // A read overtaken by a later one says nothing: the later one does.
            guard read == generation else { return }
            lastError = FailureNotice(.refresh, error: error)
        }
    }

    /// Keeps what a read returned: the periods in progress and the pages
    /// turned to, worked out from it.
    private func keep(_ read: Source, periods: [RecapPeriod]) {
        source = read
        let wanted = Set(periods).union(pages.values)
        contents = Dictionary(uniqueKeysWithValues: wanted.compactMap { period in
            makeContent(of: period).map { (period, $0) }
        })
        let current = periods.compactMap { contents[$0] }
        recaps = Dictionary(uniqueKeysWithValues: current.map { ($0.recap.period.kind, $0.recap) })
        outings = Dictionary(uniqueKeysWithValues: current.map { ($0.recap.period.kind, $0.outings) })
        water = Dictionary(uniqueKeysWithValues: current.compactMap { content in
            content.water.map { (content.recap.period.kind, $0) }
        })
        let monthBefore = periods.first { $0.kind == .month }?.earlier()
        lastOuting = Self.latestOuting(of: monthWorkouts)
            ?? monthBefore.flatMap { month in
                Self.latestOuting(of: OutingDay.days(in: month, from: read.inputs.workouts).flatMap(\.workouts))
            }
    }

    /// The iPhone recorded `session`: kept for its detail until Santé has it.
    func sessionRecorded(_ session: WorkoutSummary) {
        recordedSession = session
    }

    /// The streak over the history read, off the main actor (#786): it
    /// walks every day since the history begins.
    @concurrent
    nonisolated private static func streak(
        _ source: Source, today: Date, readsFrom: Date?
    ) async -> StreakSummary {
        StreakSummary.make(
            history: source.inputs.minutes,
            goalMinutes: source.goalMinutes,
            activeDays: source.activeDays,
            paused: source.pausedDays(today: today),
            today: today,
            readsFrom: readsFrom
        )
    }

    /// Opens on what `other` already read when this store has read nothing
    /// yet (#914): the Bilan's first opening shows the periods in progress the
    /// home card holds while its own, longer read runs.
    func seed(from other: RecapStore) {
        guard source == nil, let read = other.source else { return }
        source = read
        contents = other.contents
        recaps = other.recaps
        outings = other.outings
        water = other.water
        lastOuting = other.lastOuting
    }

    private static func latestOuting(of outings: [WorkoutSummary]) -> WorkoutSummary? {
        outings.max { $0.startedAt < $1.startedAt }
    }

    /// The recap, outings and water of a period in progress or of a page
    /// turned to (`prepare(_:)`), or `nil` before a read has returned. A
    /// lookup, safe while a view is drawn.
    func content(for period: RecapPeriod) -> RecapPeriodContent? {
        contents[period]
    }

    /// Works `period` out from the last read, and again at each read to come
    /// while it is the page of its kind. Called when a page is turned, never
    /// while a view is drawn.
    func prepare(_ period: RecapPeriod) {
        pages[period.kind] = period
        guard contents[period] == nil, let content = makeContent(of: period) else { return }
        contents[period] = content
    }

    private func makeContent(of period: RecapPeriod) -> RecapPeriodContent? {
        guard let source else { return nil }
        let outings = OutingDay.days(in: period, from: source.inputs.workouts)
        return RecapPeriodContent(
            recap: Recap.make(
                period: period,
                from: source.inputs,
                goalMinutes: source.goalMinutes,
                activeDays: source.activeDays,
                paused: source.pausedDays(today: date.now)
            ),
            outings: outings,
            headlines: Self.headlines(of: outings.flatMap(\.workouts)),
            muscles: StrengthProgress.setsByMuscle(
                in: SessionDetailStore.all(),
                during: DateInterval(start: period.start, end: period.end)
            ),
            water: source.water.map { RecapWater.make(period: period, series: $0.series, goalML: $0.goalML) }
        )
    }

    /// Each outing's figures under its name (#1340), with the sets the watch
    /// sent: worked out with the period, not by each row of the list.
    private static func headlines(of workouts: [WorkoutSummary]) -> [WorkoutSummary.ID: [SessionFigure]] {
        Dictionary(
            workouts.map { ($0.id, SessionFigures.headline(of: $0, details: SessionDetailStore.details(of: $0.outingLegs))) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    /// The outings of the last read `outing` can be merged with (issue #552).
    func mergeNeighbours(of outing: WorkoutSummary) -> (previous: WorkoutSummary?, next: WorkoutSummary?) {
        OutingMerges.neighbours(of: outing, in: source?.inputs.workouts ?? [])
    }

    /// Whether `outing` is one the wearer merged, and can separate.
    func isMerged(_ outing: WorkoutSummary) -> Bool {
        OutingMerges.isMerged(outing, in: outingMerges.read())
    }

    /// Make `outing` and `other` one outing (issue #549), then read again:
    /// Santé is not rewritten, the merge applies when it is read.
    func merge(_ outing: WorkoutSummary, with other: WorkoutSummary) async {
        guard OutingMerges.canMerge(outing, other) else { return }
        outingMerges.write(OutingMerges.merging(outing, other, in: outingMerges.read()))
        await sessionsChanged()
    }

    /// Undo the merge `outing` stands for, then read again.
    func separate(_ outing: WorkoutSummary) async {
        let merges = outingMerges.read()
        guard OutingMerges.isMerged(outing, in: merges) else { return }
        outingMerges.write(OutingMerges.separating(outing, in: merges))
        await sessionsChanged()
    }

    /// What `outing` can be merged with (issue #552), for its detail.
    /// `onChange` closes the detail before the store reads again with the
    /// outing changed.
    func mergeOptions(for outing: WorkoutSummary, onChange: @escaping () -> Void) -> OutingMergeOptions {
        let neighbours = mergeNeighbours(of: outing)
        return OutingMergeOptions(
            previous: neighbours.previous,
            next: neighbours.next,
            isMerged: isMerged(outing),
            merge: { other in
                onChange()
                Task { await self.merge(outing, with: other) }
            },
            separate: {
                onChange()
                Task { await self.separate(outing) }
            }
        )
    }

    /// Reads again once a session was deleted, merged or separated, here and
    /// in the store that shows the same sessions: the home never keeps a
    /// session the Bilan removed, nor the Bilan one the home removed.
    func sessionsChanged() async {
        await reload()
        await sibling?.reload()
    }

    /// Read again what the last read was asked for; the home's asks the
    /// pass that fills it, for everything or, for a session that just ended,
    /// for the last days alone.
    func reload(everything: Bool = true) async {
        if let passReader { return await passReader(everything) }
        guard let request = lastRequest else { return }
        await load(
            goalMinutes: request.goalMinutes,
            activeDays: request.activeDays,
            pauses: request.pauses,
            waterGoalML: request.waterGoalML,
            withHistory: request.withHistory
        )
    }

    private struct Request {
        var goalMinutes: Int
        var activeDays: Set<Weekday>
        var pauses: [StreakPause]
        var waterGoalML: Int?
        var withHistory: Bool
    }

    nonisolated private struct Source {
        var inputs: Recap.Inputs
        var water: (series: [MetricPoint], goalML: Int)?
        var goalMinutes: Int
        var activeDays: Set<Weekday>
        var pauses: [StreakPause]

        /// The days paused (#753), as the minutes read leave the pauses.
        func pausedDays(today: Date) -> Set<Date> {
            pauses.settled(history: inputs.minutes, goalMinutes: goalMinutes, today: today).days()
        }
    }

    private static func readWater(from healthWater: HealthWaterClient, daysBack: Int, isEnabled: Bool) async -> [MetricPoint]? {
        guard isEnabled else { return nil }
        return try? await healthWater.waterSeries(daysBack)
    }

    /// Everything a recap is made of, read from Santé in parallel.
    private static func readInputs(
        metrics: HealthMetricsClient,
        workouts: HealthWorkoutsClient,
        daysBack: Int
    ) async throws -> Recap.Inputs {
        async let minutes = metrics.dailyMinutes(daysBack)
        async let steps = metrics.metricSeries(.steps, daysBack)
        async let distance = metrics.metricSeries(.distance, daysBack)
        async let calories = metrics.metricSeries(.calories, daysBack)
        async let outings = workouts.recentWorkouts(daysBack)
        return try await Recap.Inputs(
            minutes: minutes,
            steps: steps,
            distance: distance,
            calories: calories,
            workouts: outings
        )
    }

    /// Days of history to read, today included, so the earliest period before
    /// those recapped is whole.
    static func daysBack(covering periods: [RecapPeriod], from now: Date, calendar: Calendar = .iso8601Monday) -> Int {
        let earliest = periods.map { $0.previous(calendar: calendar).start }.min() ?? now
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: earliest), to: calendar.startOfDay(for: now)).day ?? 0
        return days + 1
    }
}

// MARK: - The home's pass

extension RecapStore {
    /// The home's week, month and last outing, as part of `TodayStore`'s pass
    /// (#1583): `minutes` is the history that pass read, so the days' minutes
    /// are read once. With `everything`, the sessions and the series of the
    /// periods are read whole; otherwise the sessions of the last
    /// `HistoryPatch.days` are laid over what is held, and nothing is worked
    /// out again when that changes nothing. A store that holds nothing yet,
    /// or that is owed a whole read, reads everything.
    func refreshHome(
        minutes: [DailyMinutes], everything: Bool, goalMinutes: Int, activeDays: Set<Weekday>, pauses: [StreakPause] = []
    ) async {
        generation += 1
        let read = generation
        owesWholeRead = owesWholeRead || everything
        let now = date.now
        let periods = RecapPeriod.Kind.allCases.map { RecapPeriod.current($0, at: now) }
        do {
            let inputs: Recap.Inputs
            let isWhole = owesWholeRead || source == nil
            if !isWhole, let held = source {
                let recent = try await readWorkouts(HistoryPatch.days)
                inputs = held.inputs.patched(minutes: minutes, recentWorkouts: recent, at: now, calendar: .current)
                let isSame = inputs == held.inputs && held.goalMinutes == goalMinutes && held.activeDays == activeDays
                    && held.pauses == pauses
                guard !isSame else { return }
            } else {
                let daysBack = Self.daysBack(covering: periods, from: now)
                async let steps = healthMetrics.metricSeries(.steps, daysBack)
                async let distance = healthMetrics.metricSeries(.distance, daysBack)
                async let calories = healthMetrics.metricSeries(.calories, daysBack)
                async let workouts = readWorkouts(daysBack)
                inputs = try await Recap.Inputs(minutes: minutes, steps: steps, distance: distance, calories: calories, workouts: workouts)
            }
            guard read == generation else { return }
            if isWhole { owesWholeRead = false }
            keep(
                Source(inputs: inputs, water: nil, goalMinutes: goalMinutes, activeDays: activeDays, pauses: pauses),
                periods: periods
            )
            lastError = nil
        } catch {
            guard read == generation else { return }
            lastError = FailureNotice(.refresh, error: error)
        }
    }

    /// The sessions of the last `daysBack` days. A ride, a swim or a day on
    /// the slopes seen for the first time asks to read its distance (#757),
    /// then is read again behind the sheet.
    private func readWorkouts(_ daysBack: Int) async throws -> [WorkoutSummary] {
        let workouts = try await healthWorkouts.recentWorkouts(daysBack)
        let sports = Set(workouts.flatMap(\.activities).compactMap(\.sport))
        guard (try? await healthMetrics.requestSportAuthorization(sports)) == true else { return workouts }
        return try await healthWorkouts.recentWorkouts(daysBack)
    }

    /// The home's periods measured against new goals or active days, from
    /// what is held: nothing is read.
    func measureHome(goalMinutes: Int, activeDays: Set<Weekday>, pauses: [StreakPause]) {
        guard var held = source,
              held.goalMinutes != goalMinutes || held.activeDays != activeDays || held.pauses != pauses else { return }
        held.goalMinutes = goalMinutes
        held.activeDays = activeDays
        held.pauses = pauses
        let now = date.now
        keep(held, periods: RecapPeriod.Kind.allCases.map { RecapPeriod.current($0, at: now) })
    }
}

/// One period of the Bilan, as the screen draws it (issue #444).
struct RecapPeriodContent {
    let recap: Recap
    /// The period's days with their outings, in the order of the recap's days.
    let outings: [OutingDay]
    /// Each outing's figures under its name in the list, by outing.
    let headlines: [WorkoutSummary.ID: [SessionFigure]]
    /// The sets each muscle group got over the period (#885), most first;
    /// empty without a strength set.
    let muscles: [(group: StrengthMuscleGroup, sets: Int)]
    /// `nil` while hydration is off, or when the water could not be read.
    let water: RecapWater?
}
