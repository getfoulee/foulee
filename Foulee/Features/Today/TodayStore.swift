import Dependencies
import FouleeDomain
import Foundation
import Observation
import UserNotifications

/// Owns the Today snapshot and refreshes it from HealthKit.
///
/// Single error boundary (`runOrTrap`) keeps the rest of the store
/// try-catch free — every call site reads as a happy-path narrative.
@Observable
final class TodayStore {
    private(set) var snapshot: TodaySnapshot?
    private(set) var isLoading = false
    private(set) var lastError: String?

    /// Error captured by `runOrTrap` during the current pass. Published into
    /// `lastError` only at the end of `refresh()` so a transient failure
    /// doesn't pin the banner forever, and a pass in progress doesn't make
    /// it flicker off/on.
    @ObservationIgnored private var passError: String?

    /// Guards against an older in-flight `refresh()` overwriting a newer one's
    /// snapshot or error verdict — overlaps happen (observer-triggered +
    /// foreground). Same pattern as `WatchTodayStore.loadGeneration`.
    @ObservationIgnored private var refreshGeneration = 0

    /// System-level notification permission, so the hero bell can surface
    /// "refusées dans Réglages" instead of a lying "activés".
    private(set) var notificationsAuthorizationStatus: UNAuthorizationStatus = .notDetermined

    /// The forecast and the location access the weather sheet explains.
    let weather = TodayWeatherLoader()

    /// The home's week, month and last outing, filled by this store's pass
    /// and by nothing else (`TodayStore+Recap`).
    @ObservationIgnored let recap: RecapStore

    init(recap: RecapStore = .home) {
        self.recap = recap
        // A session deleted, merged or separated, or one awaited by its
        // detail: the pass reads everything again.
        recap.passReader = { [weak self] in await self?.refresh(everything: true) }
    }

    /// Garmin-only setup whose day looks behind — see `GarminFreshness`. The
    /// screen then shows "Ouvre Garmin Connect" instead of Apple-Watch-flavoured
    /// copy, which would be useless advice for this user.
    private(set) var showsGarminSyncHint = false
    /// The Garmin watch the hero offers to start on (#1483): read with each
    /// refresh, which follows a new pick in Garmin Connect, rather than
    /// decoded from storage at every render of the home.
    private(set) var garminName: String?

    @ObservationIgnored
    @Dependency(\.healthMetrics) private var healthKit

    @ObservationIgnored
    @Dependency(\.notifications) private var notifications

    /// The store's only clock. Everything dated — the header's day, which days
    /// the streak counts back over, which ISO week the bars show — reads it, so
    /// the whole screen answers for one instant. Production still gets
    /// `Date.now` (that is the live generator); a test, and the screenshot mode
    /// of issue #235, can pin the day the screen thinks it is.
    @ObservationIgnored
    @Dependency(\.date) var date
    @ObservationIgnored @Dependency(\.continuousClock) var continuousClock

    /// Mirror of the user's preferences. TodayScreen calls
    /// `apply(preferences:)` on mount and on every change so the hero
    /// card, streak threshold and walk-window countdown stay in sync
    /// with what the user picked in Onboarding / Settings.
    private(set) var stepsGoal = DailyGoals.Defaults.steps
    private(set) var minutesGoal = DailyGoals.Defaults.minutes
    private(set) var walkWindowStart: DateComponents? = DateComponents(hour: 12, minute: 0)
    private(set) var activeDays: Set<Weekday> = Weekday.workWeek
    /// Mirrored hydration prefs — only used to keep the Watch in sync (the
    /// home hydration card reads `UserPreferences` directly).
    private(set) var hydrationEnabled = false
    private(set) var hydrationGoalML = DailyGoals.Defaults.waterML
    private(set) var hydrationGlassML = DailyGoals.Defaults.glassML
    private(set) var hydrationSnoozeMinutes = 15
    /// Mirrored for the same reason as the hydration prefs: the Watch needs
    /// them to start its own sessions (issues #223, #743).
    private(set) var favoriteSports: Set<SportID> = [.walking]
    private(set) var lastSport: LastSport?

    /// Last fetched history, kept so `apply(preferences:)` can re-derive the
    /// streaks immediately when the goal or active days change.
    @ObservationIgnored private var cachedHistory: [DailyMinutes] = []
    /// The day the whole history was last read on: it is valid for that day
    /// only, kept current by `HistoryPatch`.
    @ObservationIgnored private var historyReadOn: Date?
    /// Set when the next pass must read the whole history whatever the day:
    /// a session changed, the app came back from the background, or the last
    /// read failed.
    @ObservationIgnored var needsWholeHistory = true
    /// The first day Santé shares, when only part of the history is (#1055).
    @ObservationIgnored private var historyStart: Date?
    /// The last forecast read, laid into each pass's snapshot.
    @ObservationIgnored private var forecast: WeatherSnapshot?
    /// The forecast being read on its own, beside the pass that asked for it.
    @ObservationIgnored private(set) var weatherRead: Task<Void, Never>?

    /// Whether the streak currently on screen was measured at all: the history
    /// was read, or an earlier read left a cache to carry forward. False on a
    /// cold launch whose first read is refused — the 0 the calculator answers
    /// there is nobody's measurement, so it must not be published outside the
    /// app (issue #200). A successful *empty* read is knowledge: it publishes
    /// an honest 0.
    @ObservationIgnored private(set) var isHistoryKnown = false

    /// Whether today's counters on screen were measured by this pass. False
    /// when the metrics read was refused: the fallback below is not this
    /// pass's measurement, so it must not overwrite the counters the widgets
    /// and the background wakes maintain (issue #201). No cache to fall back
    /// on here — unlike the history, the carry-forward source is the stored
    /// snapshot itself.
    @ObservationIgnored private(set) var isMetricsKnown = false

    /// Long-lived subscription to HealthKit changes (live step updates).
    @ObservationIgnored var observerTask: Task<Void, Never>?
    /// Set during an outing on the phone and in the background (#1479): a
    /// change in Santé is noted, not read, until the home is seen again.
    @ObservationIgnored var isObservationPaused = false
    @ObservationIgnored var missedHealthChange = false

    /// The walk baseline and the post-walk overlay (see `PendingWalkTracker`).
    @ObservationIgnored private(set) var walk = PendingWalkTracker()
    @ObservationIgnored let garmin = TodayGarminOverlay()

    /// The day as the outing started (#1212): the end adds the outing's own.
    var walkGoalDay: FinishedOutingGoal.Day? { walk.goalDay }

    /// Copy goal + window from the user's preferences. Re-derives the
    /// snapshot from the cached HealthKit history if any of them changed
    /// so the ring, streak and countdown update immediately — no need to
    /// wait for the next refresh.
    ///
    /// `preferences.activityMode` is absent below on purpose (issue #220):
    /// this method is the one place where a preference becomes a streak, so
    /// mirroring the walk/run choice here — even just into `changed` — is
    /// exactly how an existing user's series would start moving when they
    /// pick "Course". The streak stays activity-agnostic; the mode only
    /// steers what the app proposes.
    func apply(preferences: UserPreferences) {
        let newWindow = Self.window(for: preferences)
        let changed = hasChanged(preferences: preferences)
        let windowMoved = newWindow != walkWindowStart
        stepsGoal = preferences.stepsGoal
        minutesGoal = preferences.minutesGoal
        walkWindowStart = newWindow
        activeDays = preferences.activeDays
        hydrationEnabled = preferences.hydrationEnabled
        hydrationGoalML = preferences.hydrationGoalML
        hydrationGlassML = preferences.hydrationGlassML
        hydrationSnoozeMinutes = preferences.hydrationSnoozeMinutes
        favoriteSports = preferences.favoriteSports
        lastSport = preferences.lastSport
        if changed { recap.measureHome(goalMinutes: minutesGoal, activeDays: activeDays) }
        // Re-derive from the cached history (see `TodaySnapshotBuilder.rederived`).
        // Not over the last known day (#910): no history is read behind it
        // yet, and its streak would be recomputed from nothing.
        if changed, let snapshot, !snapshot.isLastKnown {
            self.snapshot = snapshotBuilder.rederived(snapshot, history: cachedHistory)
            publishToWidgets()
        }
        // The forecast is for the window's start, or for now without one: a
        // moved, added or removed window needs a new one, not the next
        // refresh's.
        if windowMoved, snapshot != nil { readWeather() }
    }

    /// Reads the forecast on its own (#1583): the position and WeatherKit can
    /// take seconds, and no pass waits for them. Passes that overlap share
    /// one request (`TodayWeatherLoader`).
    private func readWeather() {
        weatherRead = Task { await refreshWeather() }
    }

    private func refreshWeather() async {
        let window = walkWindowStart
        // A forecast for a time slot moved meanwhile is not the one to show.
        guard let forecast = await weather.forecast(windowStart: window), window == walkWindowStart else { return }
        self.forecast = forecast
        snapshot?.weather = forecast
    }

    /// Ask for HealthKit authorization and trigger an initial refresh. The
    /// position is asked at the first outing that draws a route (#757): the
    /// weather card waits for it. Idempotent — safe to call from `.task` on every appear.
    /// Always refreshes regardless of whether authorization succeeded, so
    /// the UI never gets stuck on the placeholder.
    func bootstrap() async {
        // The last known day at the first frame, refreshed below (#910).
        if snapshot == nil { snapshot = snapshotBuilder.lastKnown(SharedStore.read()) }
        // Auth errors are seeded into the refresh below: it starts each pass
        // from a clean slate, which would otherwise wipe them.
        var authError: String?
        do {
            _ = try await healthKit.requestAuthorization()
        } catch {
            authError = error.localizedDescription
        }
        await refresh(seedError: authError, everything: true)
        startObservingHealthChanges { healthKit.observeChanges() }
        // Hourly background wakes keep the widget snapshot fresh even when
        // the app stays closed all day.
        await healthKit.enableBackgroundDelivery()
    }

    /// Snapshot today's totals just before a walk begins, so when it finishes
    /// we can show the walk's contribution on top of the right baseline.
    func walkWillStart() {
        walk.walkWillStart(goalDay: goalDayNow(), now: date.now)
    }

    /// A walk just finished: overlay its steps + distance immediately (see
    /// `PendingWalkTracker`) and refresh so the home, widgets and Watch reflect
    /// it without waiting for the iPhone to flush the walk into HealthKit.
    func registerFinishedWalk(_ session: SessionRecord) async {
        // Before anything is awaited: « Voir le détail » opens on it.
        recap.sessionRecorded(session.summary)
        walk.walkFinished(steps: session.steps, distanceKm: session.distanceKm, now: date.now)
        await refresh(everything: true)
    }

    /// The home's one pass over Santé (#1583): today's figures, the days'
    /// minutes behind the streak and the week, and the week, the month and
    /// the last outing the cards show (`RecapStore.refreshHome`). Nothing
    /// else reads for the home.
    ///
    /// The whole history (`StreakCalculator.historyWindowDays`, the calendar
    /// sheet's window, so the record here can't diverge from the one shown
    /// there) is read with `everything`, on a new day and after a read that
    /// failed. Otherwise the last `HistoryPatch.days` are read and laid
    /// over the history held (#740).
    ///
    /// Always sets `snapshot`, falling back to today's figures already on
    /// screen (zeros without any) and to the last known history when a fetch
    /// fails, so the UI renders even when HealthKit is unavailable (sim, free
    /// dev signing, denied perms). Failures are surfaced via `lastError` for
    /// an in-screen banner. The forecast is read on its own and lands in the
    /// snapshot when it is there: the pass returns with Santé's figures.
    func refresh(seedError: String? = nil, everything: Bool = false) async {
        refreshGeneration += 1
        let generation = refreshGeneration
        missedHealthChange = false
        let readsEverything = readsWholeHistory(everything)
        // Clean slate for this pass (a superseded pass may have left its
        // verdict behind); bootstrap seeds its auth error here.
        passError = seedError
        isLoading = true
        defer { isLoading = false }

        // Runs on bootstrap and on every return to foreground, so a trip
        // to iOS Settings is reflected as soon as the user comes back.
        notificationsAuthorizationStatus = await notifications.authorizationStatus()

        async let metricsTask: HealthMetrics? = runOrTrap(generation: generation) {
            try await healthKit.todayMetrics()
        }
        readWeather()
        async let historyTask: [DailyMinutes]? = runOrTrap(generation: generation) {
            try await healthKit.dailyMinutes(readsEverything ? StreakCalculator.historyWindowDays : HistoryPatch.days)
        }
        // Non-throwing by design: a missing verdict only means "no adapted
        // hint", never a data error worth showing the user.
        async let garminTask = healthKit.garminStatus()
        // What Santé shares only changes in the Réglages, away from the app.
        let heldHistoryStart = historyStart
        async let historyStartTask = readsEverything ? healthKit.historyStart() : heldHistoryStart

        let fetchedMetrics = await metricsTask
        // A failed read keeps today's figures on screen (#1557).
        let metrics = fetchedMetrics.map(garmin.metrics) ?? snapshotBuilder.keptCounters(snapshot) ?? .zero
        // Metrics return first; commit the walk baseline and overlay verdict
        // promptly: walkWillStart() must not read a stale baseline while the
        // history is read.
        if generation == refreshGeneration {
            // Same rule for the metrics leg as for the history (issue #201): a
            // refused read means "no new counters", not "zero steps". The
            // kept figures above still render the screen, with the banner to
            // explain them, but only a leg that answered may rewrite the
            // counters the widgets read.
            isMetricsKnown = fetchedMetrics != nil
            // …and only such a leg may move the walk baseline (issue #203).
            walk.measured(fetchedMetrics, now: date.now)
        }
        let readHistory = await historyTask
        // What a failed read missed is not known: the next one reads it all.
        if readHistory == nil { needsWholeHistory = true }
        let garminStatus = await garminTask
        let readHistoryStart = await historyStartTask
        // A newer refresh() started while these fetches were in flight — let
        // it publish; this pass's data (and error verdict) is already stale.
        guard generation == refreshGeneration else { return }
        historyStart = readHistoryStart
        let fetchedHistory = readHistory.map { currentHistory(read: $0, isWhole: readsEverything) }
        // A failed history read is "no new data", not "no days" (#200): only
        // the failure carries the last known history forward — streak, record,
        // week bars — so today's bar can lag the hero's minutes until a read
        // succeeds. With nothing cached, `isHistoryKnown` keeps the computed 0
        // inside the app instead of publishing it.
        isHistoryKnown = fetchedHistory != nil || !cachedHistory.isEmpty
        let history = fetchedHistory ?? cachedHistory
        cachedHistory = history
        showsGarminSyncHint = garmin.needsSyncHint(garminStatus)
        garminName = GarminDeviceStore.read().first?.friendlyName
        // The optimistic post-walk overlay rides on top (see `PendingWalkTracker`).
        snapshot = snapshotBuilder.snapshot(
            metrics: walk.overlaid(metrics),
            history: history,
            weather: forecast ?? TodayWeatherLoader.unavailable
        )
        if fetchedMetrics != nil { FluidityMilestones.endTodayData() }
        publishToWidgets()
        // This pass's verdict, once its figures are out: a transient failure
        // must not pin the banner, nor clearing it mid-pass make it flicker.
        lastError = passError
        passError = nil
        // The week and the last outing, from the history just read; without
        // one, they stay as they were.
        guard isHistoryKnown else { return }
        await recap.refreshHome(minutes: history, everything: readsEverything, goalMinutes: minutesGoal, activeDays: activeDays)
    }

    /// Whether this pass reads the whole history: asked to, on a new day, or
    /// while a whole read is still owed. Owed until one is published, so a
    /// pass that overtakes this one reads everything too.
    private func readsWholeHistory(_ everything: Bool) -> Bool {
        let isCurrent = historyReadOn.map { Calendar.current.isDate($0, inSameDayAs: date.now) } ?? false
        needsWholeHistory = needsWholeHistory || everything || !isCurrent
        return needsWholeHistory
    }

    /// The history as it stands once this pass has `read`: the whole of it,
    /// or the days read again laid over the history held (`HistoryPatch`).
    private func currentHistory(read: [DailyMinutes], isWhole: Bool) -> [DailyMinutes] {
        let now = date.now
        guard isWhole else { return HistoryPatch.minutes(cachedHistory, recent: read, endingOn: now, calendar: .current) }
        historyReadOn = now
        needsWholeHistory = false
        return read
    }

    /// The home's outline while the very first launch waits for Santé (#1318).
    var outline: TodaySnapshot { snapshotBuilder.outline }

    /// The day's derivation, at the store's one instant.
    private var snapshotBuilder: TodaySnapshotBuilder {
        TodaySnapshotBuilder(
            stepsGoal: stepsGoal,
            minutesGoal: minutesGoal,
            activeDays: activeDays,
            walkWindowStart: walkWindowStart,
            historyStart: historyStart,
            now: date.now
        )
    }
}

// MARK: - Error boundary

private extension TodayStore {
    func runOrTrap<T: Sendable>(
        generation: Int? = nil,
        _ body: () async throws -> T
    ) async -> T? {
        do {
            return try await body()
        } catch {
            // A superseded pass's failure is as stale as its data — only the
            // pass that will publish may record its verdict.
            if generation == nil || generation == refreshGeneration {
                passError = error.localizedDescription
            }
            return nil
        }
    }
}

extension TodayStore {
    /// Today's minutes, goal and streak; no minutes from another day. Today
    /// is planned when it is one of the active days, as the streak reads them.
    fileprivate func goalDayNow() -> FinishedOutingGoal.Day? {
        snapshot.map { day in
            let now = date.now
            let isToday = Calendar.current.isDate(day.date, inSameDayAs: now)
            return FinishedOutingGoal.Day(
                minutes: isToday ? day.minutes : 0,
                goal: minutesGoal,
                streak: day.streak,
                isPlanned: StreakCalculator.isActive(now, activeDays: activeDays)
            )
        }
    }
}
