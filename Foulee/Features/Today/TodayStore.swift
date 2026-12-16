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

    /// Tells the weather sheet a refused location from a silent WeatherKit (#611).
    private(set) var locationAccess = Access.unknown

    /// Garmin-only setup whose day looks behind — see `GarminFreshness`. The
    /// screen then shows "Ouvre Garmin Connect" instead of Apple-Watch-flavoured
    /// copy, which would be useless advice for this user.
    private(set) var showsGarminSyncHint = false

    @ObservationIgnored
    @Dependency(\.healthKit) private var healthKit

    @ObservationIgnored
    @Dependency(\.notifications) private var notifications

    @ObservationIgnored
    @Dependency(\.location) private var location

    @ObservationIgnored
    @Dependency(\.weather) private var weather

    /// The store's only clock. Everything dated — the header's day, which days
    /// the streak counts back over, which ISO week the bars show — reads it, so
    /// the whole screen answers for one instant. Production still gets
    /// `Date.now` (that is the live generator); a test, and the screenshot mode
    /// of issue #235, can pin the day the screen thinks it is.
    @ObservationIgnored
    @Dependency(\.date) private var date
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
    /// The first day Santé shares, when only part of the history is (#1055).
    @ObservationIgnored var historyStart: Date?

    /// Whether the streak currently on screen was measured at all: the history
    /// was read, or an earlier read left a cache to carry forward. False on a
    /// cold launch whose first read is refused — the 0 the calculator answers
    /// there is nobody's measurement, so it must not be published outside the
    /// app (issue #200). A successful *empty* read is knowledge: it publishes
    /// an honest 0.
    @ObservationIgnored private(set) var isHistoryKnown = false

    /// Whether today's counters on screen were measured at all. False when the
    /// metrics read was refused: the `.zero` fallback below is nobody's
    /// measurement either, so it must not overwrite the counters the widgets
    /// and the background wakes maintain (issue #201). No cache to fall back
    /// on here — unlike the history, the carry-forward source is the stored
    /// snapshot itself.
    @ObservationIgnored private(set) var isMetricsKnown = false

    /// Long-lived subscription to HealthKit changes (live step updates).
    @ObservationIgnored var observerTask: Task<Void, Never>?

    /// Optimistic overlay applied right after a walk so the home + widgets show
    /// it instantly. The iPhone takes up to a minute to flush a walk's steps and
    /// distance into HealthKit, and waiting for that is what made the dashboard
    /// feel stale. `target` is the total we expect once HealthKit catches up
    /// (pre-walk baseline + the walk's own measurement); we display
    /// `max(healthKit, target)`, so the overlay dissolves by itself the moment
    /// HealthKit reaches it — it can never double-count. Only steps + distance,
    /// which the walk measures directly; minutes/calories stay HealthKit-driven
    /// (faking exercise minutes could falsely complete a streak).
    struct PendingSession {
        var targetSteps: Int
        var targetDistanceKm: Double
        /// startOfDay when the walk was registered — the overlay is only
        /// meaningful for that day's totals.
        var day: Date
        var registeredAt: Date
    }
    @ObservationIgnored private(set) var pendingWalk: PendingSession?

    @ObservationIgnored private var walkBaselineSteps = 0
    /// The day as the outing started (#1212): the end adds the outing's own.
    @ObservationIgnored private(set) var walkGoalDay: FinishedOutingGoal.Day?
    @ObservationIgnored private var walkBaselineDistanceKm = 0.0

    /// Last raw HealthKit totals (no overlay applied), so `walkWillStart`
    /// baselines on real data — a snapshot-based baseline would compound the
    /// previous walk's overlay into the next walk's target.
    @ObservationIgnored private var lastRawMetrics: HealthMetrics = .zero

    /// The day `lastRawMetrics` was measured on. Kept because that baseline
    /// survives failed reads (issue #203): without a stamp, an evening total
    /// would baseline a walk taken after midnight and the overlay would show
    /// yesterday's steps plus the walk as today's — for as long as the reads
    /// keep failing, and beyond, since a caught-up read can't retire a target
    /// that high.
    @ObservationIgnored private var lastRawMetricsDay: Date?

    /// The overlay is a short-lived patch while HealthKit reconciles a walk,
    /// not a durable state — past this, trust HealthKit even if it never
    /// reaches the target.
    private static let pendingWalkLifetime: TimeInterval = 60 * 60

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
        // Re-derive from the cached history: changing the goal or the active
        // days changes both the ring threshold and which missed days break the
        // streak, so recompute the streaks rather than copying the old ones.
        // Not over the last known day (#910): no history is read behind it
        // yet, and its streak would be recomputed from nothing.
        if changed, let snapshot, !snapshot.isLastKnown {
            self.snapshot = TodaySnapshot(
                date: snapshot.date,
                steps: snapshot.steps,
                stepsGoal: stepsGoal,
                minutes: snapshot.minutes,
                minutesGoal: minutesGoal,
                distanceKm: snapshot.distanceKm,
                calories: snapshot.calories,
                streak: StreakCalculator.current(
                    history: cachedHistory,
                    goalMinutes: minutesGoal,
                    activeDays: activeDays,
                    today: date.now
                ),
                bestStreak: StreakCalculator.best(
                    history: cachedHistory,
                    goalMinutes: minutesGoal,
                    activeWeekdays: activeDays.calendarWeekdays
                ),
                streakLimit: streakLimit(history: cachedHistory, today: date.now),
                weather: snapshot.weather,
                weekMinutes: snapshot.weekMinutes,
                walkWindowStart: walkWindowStart,
                hasWalkedToday: snapshot.minutes >= minutesGoal,
                isRestDay: isTodayRestDay
            )
            publishToWidgets()
        }
        // The forecast is for the window's start, or for now without one: a
        // moved, added or removed window needs a new one, not the next
        // refresh's.
        if windowMoved, snapshot != nil { Task { await refreshWeather() } }
    }

    func refreshWeather() async {
        guard let weather = await fetchWeatherIfAuthorized() else { return }
        snapshot?.weather = weather
    }

    /// Ask for HealthKit authorization and trigger an initial refresh. The
    /// position is asked at the first outing that draws a route (#757): the
    /// weather card waits for it. Idempotent — safe to call from `.task` on every appear.
    /// Always refreshes regardless of whether authorization succeeded, so
    /// the UI never gets stuck on the placeholder.
    func bootstrap() async {
        // The last known day at the first frame, refreshed below (#910).
        if snapshot == nil { snapshot = lastKnownSnapshot(SharedStore.read(), now: date.now) }
        // Auth errors are seeded into the refresh below: it starts each pass
        // from a clean slate, which would otherwise wipe them.
        var authError: String?
        do {
            _ = try await healthKit.requestAuthorization()
        } catch {
            authError = error.localizedDescription
        }
        await refresh(seedError: authError)
        startObservingHealthChanges { healthKit.observeChanges() }
        // Hourly background wakes keep the widget snapshot fresh even when
        // the app stays closed all day.
        await healthKit.enableBackgroundDelivery()
    }

    /// Snapshot today's totals just before a walk begins, so when it finishes
    /// we can show the walk's contribution on top of the right baseline.
    ///
    /// A baseline measured on another day is worth no more than an unmeasured
    /// one: today starts at 0, and the overlay covers the walk alone.
    func walkWillStart() {
        walkGoalDay = goalDayNow()
        guard lastRawMetricsDay == Calendar.current.startOfDay(for: date.now) else {
            walkBaselineSteps = 0
            walkBaselineDistanceKm = 0
            return
        }
        walkBaselineSteps = lastRawMetrics.steps
        walkBaselineDistanceKm = lastRawMetrics.distanceKm
    }

    /// A walk just finished: overlay its steps + distance immediately (see
    /// `PendingSession`) and refresh so the home, widgets and Watch reflect it
    /// without waiting for the iPhone to flush the walk into HealthKit.
    func registerFinishedWalk(_ session: SessionRecord) async {
        let now = date.now
        pendingWalk = PendingSession(
            targetSteps: walkBaselineSteps + session.steps,
            targetDistanceKm: walkBaselineDistanceKm + session.distanceKm,
            day: Calendar.current.startOfDay(for: now),
            registeredAt: now
        )
        await refresh()
    }

    /// Re-fetches today's metrics + midday weather + the full streak history
    /// (`StreakCalculator.historyWindowDays` — same window as the calendar
    /// sheet, so the record here can't diverge from the one shown there) in
    /// parallel. Always sets `snapshot` — falling back to zeros for
    /// metrics and to the last known history when a fetch fails — so the
    /// UI renders even when HealthKit/WeatherKit are unavailable (sim, free
    /// dev signing, denied perms). Failures are surfaced via `lastError`
    /// for an in-screen banner.
    func refresh(seedError: String? = nil) async {
        refreshGeneration += 1
        let generation = refreshGeneration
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
        async let weatherTask: WeatherSnapshot? = fetchWeatherIfAuthorized()
        async let historyTask: [DailyMinutes]? = runOrTrap(generation: generation) {
            try await healthKit.dailyMinutes(StreakCalculator.historyWindowDays)
        }
        // Non-throwing by design: a missing verdict only means "no adapted
        // hint", never a data error worth showing the user.
        async let garminTask = healthKit.garminStatus()
        async let historyStartTask = healthKit.historyStart()

        let fetchedMetrics = await metricsTask
        let metrics = metricsWithGarminOverlay(fetchedMetrics)
        // Metrics return first (local HealthKit); commit the walk baseline
        // and overlay verdict promptly — weather can take seconds, and
        // walkWillStart() must not read a stale baseline in the meantime.
        if generation == refreshGeneration {
            // Same rule for the metrics leg as for the history (issue #201): a
            // refused read means "no new counters", not "zero steps". The
            // `.zero` above still renders the screen — with the banner to
            // explain it — but only a leg that answered may rewrite the
            // counters the widgets read.
            isMetricsKnown = fetchedMetrics != nil
            // …and only such a leg may move the walk baseline (issue #203):
            // baselining the next walk on an unmeasured 0 would make the
            // post-walk overlay target far too low, so it would dissolve at
            // once instead of covering the HealthKit lag it exists for. Stamped
            // with the day it was measured on, so it can't outlive it.
            if let fetchedMetrics {
                lastRawMetrics = fetchedMetrics
                lastRawMetricsDay = Calendar.current.startOfDay(for: date.now)
            }
            dropPendingWalkIfStale(metrics: fetchedMetrics)
        }
        let fetchedHistory = await historyTask
        let garmin = await garminTask
        historyStart = await historyStartTask
        // A newer refresh() started while these fetches were in flight — let
        // it publish; this pass's data (and error verdict) is already stale.
        guard generation == refreshGeneration else { return }
        // A failed history read is "no new data", not "no days" (#200): only
        // the failure carries the last known history forward — streak, record,
        // week bars — so today's bar can lag the hero's minutes until a read
        // succeeds. With nothing cached, `isHistoryKnown` keeps the computed 0
        // inside the app instead of publishing it.
        isHistoryKnown = fetchedHistory != nil || !cachedHistory.isEmpty
        let history = fetchedHistory ?? cachedHistory
        cachedHistory = history
        // Short-circuited on purpose: the freshness verdict is only computed
        // once a Garmin source exists, so a refresh on an Apple-only setup
        // decides nothing from the clock beyond the baseline's day stamp — as
        // it did before this hint existed.
        showsGarminSyncHint = garmin.hasGarminSource
            && GarminFreshness.needsSyncHint(status: garmin, now: date.now)
        snapshot = makeSnapshot(from: metrics, weather: nil, history: history)
        if fetchedMetrics != nil { FluidityMilestones.endTodayData() }
        publishToWidgets()
        // This pass's verdict, once its figures are out: a transient failure
        // must not pin the banner, nor clearing it mid-pass make it flicker.
        lastError = passError
        passError = nil
        // The weather lands after the figures (#910): the GPS and WeatherKit
        // can take seconds, Santé does not.
        guard let weather = await weatherTask, generation == refreshGeneration else { return }
        snapshot?.weather = weather
    }

    /// Drop the post-walk overlay once HealthKit's own step count reaches the
    /// expected total — from there real data is complete, and keeping the
    /// overlay could mask a later edit/deletion in the Health app. The target
    /// gets a small tolerance because CMPedometer (which measured the walk)
    /// usually counts a bit more than the coprocessor total HealthKit reports —
    /// and the app deliberately never writes steps itself. Also drop it when
    /// the day changes or after `pendingWalkLifetime`: a stale overlay would
    /// show yesterday's post-walk totals as today's, in the app and widgets.
    ///
    /// `metrics` is nil when the read was refused (issue #203). Only a measured
    /// total can prove HealthKit caught up — a `.zero` fallback would clear a
    /// short walk's overlay outright, its target sitting inside the tolerance.
    /// The two clock-based reasons need no measurement and keep running: an
    /// overlay from yesterday must expire even if today's read fails, or it
    /// would ride the new day for as long as the reads keep failing.
    private func dropPendingWalkIfStale(metrics: HealthMetrics?) {
        guard let pending = pendingWalk else { return }
        let now = date.now
        let tolerance = max(50, pending.targetSteps / 50)
        let caughtUp = metrics.map { $0.steps >= pending.targetSteps - tolerance } ?? false
        let dayChanged = Calendar.current.startOfDay(for: now) != pending.day
        let expired = now.timeIntervalSince(pending.registeredAt) >= Self.pendingWalkLifetime
        if caughtUp || dayChanged || expired {
            pendingWalk = nil
        }
    }

    /// The hour the forecast is for: today at the start of the time slot, or
    /// now without one (#931).
    private var forecastTime: Date {
        let now = date.now
        guard let walkWindowStart else { return now }
        return Calendar.current.date(
            bySettingHour: walkWindowStart.hour ?? 12,
            minute: walkWindowStart.minute ?? 0,
            second: 0,
            of: now
        ) ?? now
    }

    private func fetchWeatherIfAuthorized() async -> WeatherSnapshot? {
        guard let coordinate = await location.currentLocation() else {
            // Read only when it matters: a fix already says it is granted.
            locationAccess = await location.access()
            return nil
        }
        locationAccess = .granted
        // Weather is non-critical and self-evident — its card just hides when
        // unavailable. Don't route a transient WeatherKit failure (rate limits,
        // flaky network) through `lastError`: that raises the Health-data banner
        // which wrongly tells the user to check their Santé permissions.
        return try? await weather.forecast(coordinate, forecastTime)
    }

    private func makeSnapshot(
        from metrics: HealthMetrics,
        weather: WeatherSnapshot?,
        history: [DailyMinutes]
    ) -> TodaySnapshot {
        let currentStreak = StreakCalculator.current(
            history: history,
            goalMinutes: minutesGoal,
            activeDays: activeDays,
            today: date.now
        )
        let bestStreak = StreakCalculator.best(
            history: history,
            goalMinutes: minutesGoal,
            activeWeekdays: activeDays.calendarWeekdays
        )
        // Apply the optimistic post-walk overlay: show the freshly-walked steps
        // and distance until HealthKit's own totals reach them (see PendingSession).
        let displaySteps = max(metrics.steps, pendingWalk?.targetSteps ?? 0)
        let displayDistanceKm = max(metrics.distanceKm, pendingWalk?.targetDistanceKm ?? 0)
        return TodaySnapshot(
            date: date.now,
            steps: displaySteps,
            stepsGoal: stepsGoal,
            minutes: metrics.activeMinutes,
            minutesGoal: minutesGoal,
            distanceKm: displayDistanceKm,
            calories: metrics.activeCalories,
            streak: currentStreak,
            bestStreak: bestStreak,
            streakLimit: streakLimit(history: history, today: date.now),
            weather: weather ?? snapshot?.weather ?? Self.unavailableWeather,
            weekMinutes: currentWeekMinutes(history: history),
            walkWindowStart: walkWindowStart,
            hasWalkedToday: metrics.activeMinutes >= minutesGoal,
            isRestDay: isTodayRestDay
        )
    }

    /// Today isn't one of the user's active weekdays — no walk is planned.
    private var isTodayRestDay: Bool {
        let weekday = Calendar.current.component(.weekday, from: date.now)
        return !activeDays.calendarWeekdays.contains(weekday)
    }

    /// Minutes for Monday → Sunday of the **current** ISO week — the « Semaine »
    /// tab's minutes tile and the widgets. Days that haven't
    /// happened yet (and days missing from the history) come out as 0.
    private func currentWeekMinutes(history: [DailyMinutes]) -> [Int] {
        let calendar = Calendar.iso8601Monday
        let byDay = Dictionary(uniqueKeysWithValues: history.map {
            (calendar.startOfDay(for: $0.date), $0.minutes)
        })
        let days = ISOWeek.days(containing: date.now, calendar: calendar)
        guard days.count == 7 else { return Array(repeating: 0, count: 7) }
        return days.map { byDay[$0] ?? 0 }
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
    /// Today's minutes, goal and streak; no minutes from another day.
    fileprivate func goalDayNow() -> FinishedOutingGoal.Day? {
        snapshot.map { day in
            let isToday = Calendar.current.isDate(day.date, inSameDayAs: date.now)
            return FinishedOutingGoal.Day(minutes: isToday ? day.minutes : 0, goal: minutesGoal, streak: day.streak)
        }
    }
}
