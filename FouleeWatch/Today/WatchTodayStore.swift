import Dependencies
import FouleeDomain
import Foundation
import Observation
import WidgetKit

/// Today's at-a-glance numbers for the watch home: steps, exercise minutes,
/// distance and calories come straight from the watch's HealthKit (today's
/// data is always present locally). The streak is *not* recomputed here — the
/// watch keeps only a few days of history, so it would undercount long streaks.
/// It's the value the phone computed and synced (`WatchSyncStore`).
@Observable
final class WatchTodayStore {
    private(set) var steps = 0
    private(set) var minutes = 0
    private(set) var distanceKm = 0.0
    private(set) var calories = 0
    private(set) var streak = 0
    /// At least `streak` days: the iPhone reads only part of Santé (#1149).
    private(set) var streakIsAtLeast = false
    private(set) var stepsGoal = WatchSyncPayload.defaultStepsGoal
    private(set) var minutesGoal = WatchSyncPayload.defaultMinutesGoal
    private(set) var waterML = 0
    private(set) var hydrationEnabled = false
    private(set) var hydrationGoalML = DailyGoals.Defaults.waterML
    private(set) var hydrationGlassML = DailyGoals.Defaults.glassML
    /// Whether the phone ever synced a payload — false means "never paired /
    /// phone app never opened", which the UI surfaces instead of hiding
    /// phone-derived content silently.
    private(set) var hasPhoneSync = false
    private(set) var isLoading = true
    /// Whether today's Health figures have been read once (#915): until then
    /// the tiles are drawn as placeholders of the same size, not as zeros.
    private(set) var hasHealthFigures = false
    /// What « Démarrer » starts and « Autre sport » lists, and the routines
    /// the iPhone prepared (#884): decoded from the App Group when the store
    /// reads the phone's state, not on every pass of the home's body (#915).
    private(set) var sportChoice = SportChoice.resolve(last: nil, favorites: [.walking])
    private(set) var routines: [Routine] = []
    /// The interval plans last started on the wrist, offered again by
    /// « Autre sport ».
    private(set) var lastIntervals: [SavedIntervals] = []
    /// The user explicitly denied writing `dietaryWater` on the watch — the
    /// hydration card explains it instead of showing a dead "J'ai bu" button.
    /// Write denial is detectable via `authorizationStatus`; read denial is
    /// not (queries just return zeros, by HealthKit design).
    private(set) var waterDenied = false
    /// Set when the last glass failed to save — cleared on the next success.
    private(set) var hydrationError: String?
    /// A glass on its way to Santé, or back out of it (#1327): the card feels
    /// it and greys its buttons at the tap, not when Santé answers.
    private(set) var glassWrite: GlassWrite?
    /// The glass just logged, in millilitres, for `undoDuration`: « Annuler »
    /// takes it back (#1327).
    private(set) var undoableGlassML: Int?

    enum GlassWrite: Equatable {
        case adding
        case removing
    }

    /// How long « Annuler » stays under a glass just logged (#1327).
    static let undoDuration: Duration = .seconds(5)

    /// Santé, behind a facade a test can fake (#789). It asks for access once
    /// per launch, not at every load and every glass (#1067).
    @ObservationIgnored private let health: WatchDayHealth
    /// Where the phone's state is read: the App Group in the app, a throwaway
    /// suite in a test, so suites running in parallel never share it (#1136).
    @ObservationIgnored private let defaults: UserDefaults
    /// Guards against an older in-flight `load()` overwriting a newer one (the
    /// same race the phone's HydrationStore has — see its `refreshGeneration`).
    @ObservationIgnored private var loadGeneration = 0
    @ObservationIgnored private var isObservingWater = false
    /// Santé's water observer has called once: HealthKit calls it as it
    /// registers, before any change.
    @ObservationIgnored private var waterObserverHasCalled = false
    /// How many `load()` are reading the day now. Not `isLoading`, which is
    /// true until the first load ends, started or not.
    @ObservationIgnored private var loadsInFlight = 0
    /// The water changed while a `load()` was reading the day.
    @ObservationIgnored private var waterChangedDuringLoad = false
    /// When the figures on screen were asked of Santé, all four answered.
    @ObservationIgnored private var lastReadAt: Date?
    @ObservationIgnored @Dependency(\.date) private var date
    /// How the undo window is waited out: a sleep in the app, a gate in a test.
    @ObservationIgnored private let undoWindow: @Sendable (Duration) async -> Void
    @ObservationIgnored private var undoExpiry: Task<Void, Never>?
    /// Raw HKError descriptions are technical noise on a watch card — a fixed
    /// message tells the user what matters: it didn't count.
    private static let saveFailedMessage = String(localized: "Verre non enregistré — réessaie")
    private static let undoFailedMessage = String(localized: "Verre non retiré — retire-le dans Santé")

    /// `defaults` and `notifications` are test seams (#1136): the app binds
    /// the App Group and the default center, a test its own of each, so a
    /// signal posted by one suite never reaches another suite's store.
    init(
        health: WatchDayHealth = .live,
        defaults: UserDefaults = WatchSyncStore.sharedDefaults,
        notifications: NotificationCenter = .default,
        undoWindow: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.health = health
        self.defaults = defaults
        self.undoWindow = undoWindow
        // The phone's state is a synchronous read of the App Group: taken
        // here, the first frame already shows the real streak and the
        // hydration card instead of « 0 j » and a card that arrives late (#915).
        applySync()
        // The hydration banner's "J'ai bu" action saves from another object
        // (`WatchHydrationNotificationCenter`) — its denial / failed save
        // reaches the card only through these signals. The store lives as
        // long as the app, so the observations are never removed; `weak self`
        // keeps a stray observer inert.
        _ = notifications.addObserver(
            forName: .watchHydrationActionFailed, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in self?.hydrationError = Self.saveFailedMessage }
        }
        _ = notifications.addObserver(
            forName: .watchHydrationActionDenied, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in self?.waterDenied = true }
        }
        // A confirmed successful save clears the failure — otherwise a
        // banner retry that works would leave « non enregistré » stuck on
        // the card until the next in-app log.
        _ = notifications.addObserver(
            forName: HydrationNotification.actionHandled, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in self?.hydrationError = nil }
        }
    }

    /// Re-read the water whenever `dietaryWater` changes in Health, including
    /// water that synced in from the iPhone, so the watch card reflects it
    /// without the user reopening the app. Idempotent; safe to call on appear.
    func startObserving() {
        #if DEBUG
        // Capture mode (issue #239): the numbers are seeded and never change,
        // so there is nothing to observe — and an observer is a HealthKit
        // registration a capture run has no business making.
        guard !WatchScreenshotMode.isActive else { return }
        #endif
        guard !isObservingWater, health.isAvailable() else { return }
        health.observeWater { [weak self] in
            Task { @MainActor in await self?.waterChanged() }
        }
        isObservingWater = true
    }

    /// The water changed in Santé: one read, not `load()`'s five and its
    /// authorization, at home as in a session.
    ///
    /// The call HealthKit makes as the observer registers is dropped while
    /// the load that registered it runs: that load reads the water itself.
    /// A later change landing during a load is read once the load is over,
    /// so the load's own figures are not thrown away as stale.
    private func waterChanged() async {
        let isRegistration = !waterObserverHasCalled
        waterObserverHasCalled = true
        guard loadsInFlight == 0 else {
            waterChangedDuringLoad = waterChangedDuringLoad || !isRegistration
            return
        }
        await refreshWater()
    }

    func load() async {
        #if DEBUG
        // Capture mode (issue #239) — the one branch in this file's production
        // path. It returns before the phone payload is read and before
        // Santé is touched at all: no authorization request, no
        // query, nothing written. Split into `applyScreenshotSeed()` so a test
        // can drive it without activating the mode process-wide.
        if WatchScreenshotMode.isActive {
            applyScreenshotSeed()
            return
        }
        #endif
        loadGeneration += 1
        let generation = loadGeneration
        let askedAt = date.now
        isLoading = true
        loadsInFlight += 1
        defer {
            isLoading = false
            loadsInFlight -= 1
        }

        // Streak + goals come from the phone (source of truth).
        applySync()

        guard health.isAvailable() else { return }
        await health.requestAccess()
        waterDenied = await health.waterWriteDenied()

        async let stepsValue = sumToday(.steps)
        async let minutesValue = sumToday(.minutes)
        async let distanceValue = sumToday(.distance)
        async let caloriesValue = sumToday(.calories)
        async let waterValue = health.waterToday()

        let newSteps = await stepsValue
        let newMinutes = await minutesValue
        let newDistance = await distanceValue
        let newCalories = await caloriesValue
        let newWater = await waterValue

        // A newer load() started while these reads were in flight — don't let
        // this stale result overwrite it (e.g. logging a glass right after the
        // watch comes to the wrist, which both kick off a load).
        guard generation == loadGeneration else { return }
        // A read HealthKit refused keeps the figure on screen: drawing a 0
        // would be a fake value, not an empty one.
        if let newSteps { steps = Int(newSteps) }
        if let newMinutes { minutes = Int(newMinutes) }
        if let newDistance { distanceKm = newDistance }
        if let newCalories { calories = Int(newCalories) }
        if let newWater { waterML = Int(newWater) }
        hasHealthFigures = true
        // A read Santé refused, on a locked watch for one, is tried again at
        // the next raise.
        if newSteps != nil, newMinutes != nil, newDistance != nil, newCalories != nil { lastReadAt = askedAt }
        guard waterChangedDuringLoad else { return }
        waterChangedDuringLoad = false
        await refreshWater()
    }

    /// Streak, goals, hydration settings, sports and routines, as the phone
    /// last synced them.
    private func applySync() {
        let sync = WatchSyncStore.read(from: defaults)
        hasPhoneSync = sync != nil
        streak = sync?.streak ?? 0
        streakIsAtLeast = sync?.streakIsAtLeast ?? false
        stepsGoal = sync?.stepsGoal ?? WatchSyncPayload.defaultStepsGoal
        minutesGoal = sync?.minutesGoal ?? WatchSyncPayload.defaultMinutesGoal
        hydrationEnabled = sync?.hydrationEnabled ?? false
        hydrationGoalML = sync?.hydrationGoalML ?? DailyGoals.Defaults.waterML
        hydrationGlassML = sync?.hydrationGlassML ?? DailyGoals.Defaults.glassML
        sportChoice = WatchRootView.sportChoice(syncedTo: defaults)
        routines = RoutineBookPreference.read(from: defaults)?.routines ?? []
        lastIntervals = IntervalPlanPreference.saved(
            among: sportChoice.sections.favorites + sportChoice.sections.others,
            from: defaults
        )
    }

    /// Refresh only what the session's « Journée » page draws (issue #280).
    ///
    /// **Not `load()`.** That one asks for authorization and fires five
    /// queries, which is a lot to repeat every minute on a wrist already
    /// running a workout session, a motion stream and a clock. Authorization
    /// was granted when the session started — asking again mid-outing would put
    /// a second sheet on screen for nothing.
    ///
    /// The streak and the goals cost no query at all: they are the phone's,
    /// read synchronously out of the app group, so the page draws filled the
    /// instant it appears and only the two numerators arrive late.
    ///
    /// **The day's steps are read, never accumulated.** Adding the session's
    /// own counters to the day's would double-count for as long as HealthKit
    /// takes to publish the wrist's samples — and the error would read as a
    /// generous day rather than as a bug.
    func refreshForSession() async {
        #if DEBUG
        // Capture mode (issue #239): same seeded day as `load()`, and for the
        // same reason — a capture must query nothing.
        if WatchScreenshotMode.isActive {
            applyScreenshotSeed()
            return
        }
        #endif
        let sync = WatchSyncStore.read(from: defaults)
        hasPhoneSync = sync != nil
        streak = sync?.streak ?? 0
        streakIsAtLeast = sync?.streakIsAtLeast ?? false
        stepsGoal = sync?.stepsGoal ?? WatchSyncPayload.defaultStepsGoal
        minutesGoal = sync?.minutesGoal ?? WatchSyncPayload.defaultMinutesGoal

        guard health.isAvailable() else { return }
        // Shares `load()`'s generation counter rather than keeping its own: the
        // two write the same properties, and a `load()` triggered by the water
        // observer can land in the middle of this one.
        loadGeneration += 1
        let generation = loadGeneration
        async let stepsValue = sumToday(.steps)
        async let minutesValue = sumToday(.minutes)
        let newSteps = await stepsValue
        let newMinutes = await minutesValue
        guard generation == loadGeneration else { return }
        if let newSteps { steps = Int(newSteps) }
        if let newMinutes { minutes = Int(newMinutes) }
    }

    /// Log one glass (the phone-synced glass size) to Health, then re-read and
    /// refresh the complication. Asks for access itself, once, so it works
    /// even when `load()` hasn't run yet, and surfaces denial / a failed save
    /// instead of silently dropping the glass.
    func logGlass() async {
        #if DEBUG
        // Capture mode (issue #239): « J'ai bu » is on screen in the hydration
        // capture. Tapping it must save no `dietaryWater` sample — and the card
        // keeps showing the seeded intake, which is what makes the capture
        // reproducible anyway.
        guard !WatchScreenshotMode.isActive else { return }
        #endif
        guard health.isAvailable(), glassWrite == nil else { return }
        glassWrite = .adding
        defer { glassWrite = nil }
        await health.requestAccess()
        switch await health.logGlass(hydrationGlassML) {
        case .logged(let milliliters):
            waterDenied = false
            hydrationError = nil
            offerUndo(milliliters)
        case .denied:
            waterDenied = true
            return
        case .unavailable:
            return
        case .notDetermined, .failed:
            hydrationError = Self.saveFailedMessage
            return
        }
        WidgetCenter.shared.reloadTimelines(ofKind: WatchComplicationKind.hydration)
        await refreshWater()
    }

    /// « Annuler » under a glass just logged (#1327): takes it back out of Santé.
    func undoGlass() async {
        guard undoableGlassML != nil, glassWrite == nil else { return }
        undoExpiry?.cancel()
        undoableGlassML = nil
        glassWrite = .removing
        defer { glassWrite = nil }
        guard await health.removeLastGlass() else {
            hydrationError = Self.undoFailedMessage
            return
        }
        hydrationError = nil
        WidgetCenter.shared.reloadTimelines(ofKind: WatchComplicationKind.hydration)
        await refreshWater()
    }

    /// Keep « Annuler » under the glass for `undoDuration`; a newer glass
    /// starts the wait again.
    private func offerUndo(_ milliliters: Int) {
        undoExpiry?.cancel()
        undoableGlassML = milliliters
        let wait = undoWindow
        undoExpiry = Task { [weak self] in
            await wait(Self.undoDuration)
            guard !Task.isCancelled else { return }
            self?.undoableGlassML = nil
        }
    }

    /// Re-read today's water, and nothing else.
    ///
    /// Logging a glass changes one number, so `load()` — authorization plus
    /// five queries — was always more than this needed. It became worth fixing
    /// with issue #281: « J'ai bu » is now reachable *during a session*, where
    /// that path would put an authorization sheet and five queries on a wrist
    /// already running a workout, a motion stream and a clock.
    ///
    /// No capture-mode guard, and it needs none: the only caller returns before
    /// this line when the mode is on.
    private func refreshWater() async {
        guard health.isAvailable() else { return }
        loadGeneration += 1
        let generation = loadGeneration
        let value = await health.waterToday()
        guard generation == loadGeneration, let value else { return }
        waterML = Int(value)
    }

    #if DEBUG
    /// Serve the seeded day (issue #239). Pure assignment — it reads no store
    /// and no clock, so two capture runs put the same numbers on screen
    /// whatever day they run on.
    ///
    /// `hasPhoneSync` is true because the seeded install *is* a paired one:
    /// left false, the home would draw « Ouvre Foulée sur ton iPhone » across
    /// the board. `waterDenied` / `hydrationError` stay at their defaults, so
    /// the hydration card shows its button rather than a warning.
    ///
    /// Internal rather than private: `WatchScreenshotModeTests` calls it
    /// directly, which is how the seeded values are asserted without switching
    /// the mode on for the whole test process.
    func applyScreenshotSeed() {
        let seed = ScreenshotSeed.watchToday
        steps = seed.steps
        minutes = seed.minutes
        distanceKm = seed.distanceKm
        calories = seed.calories
        streak = seed.streak
        stepsGoal = seed.stepsGoal
        minutesGoal = seed.minutesGoal
        waterML = seed.waterML
        hydrationEnabled = true
        hydrationGoalML = seed.hydrationGoalML
        hydrationGlassML = seed.hydrationGlassML
        hasPhoneSync = true
        hasHealthFigures = true
        waterDenied = false
        hydrationError = nil
        isLoading = false
    }
    #endif

    /// Today's total of `metric`, or nil when HealthKit can't answer.
    private func sumToday(_ metric: MetricID) async -> Double? {
        await health.sumToday(metric)
    }
}

extension WatchTodayStore {
    /// How old the figures may be when the app comes back to the front
    /// without being read again: every wrist raise brings it back, and a
    /// minute moves the day's steps little. The water has its observer and
    /// the phone's state its own signal; neither waits for this.
    static let reloadInterval: TimeInterval = 60

    /// The app came back to the front, or the day changed: the figures on
    /// screen may be hours old. A load already reading them is enough, and
    /// so is one that read this same day less than `reloadInterval` ago.
    func reloadIfIdle() async {
        guard loadsInFlight == 0, !isFresh(at: date.now) else { return }
        await load()
    }

    private func isFresh(at now: Date) -> Bool {
        guard let lastReadAt, Calendar.current.isDate(now, inSameDayAs: lastReadAt) else { return false }
        return (0..<Self.reloadInterval).contains(now.timeIntervalSince(lastReadAt))
    }
}
