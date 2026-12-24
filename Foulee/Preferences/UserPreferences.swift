import Dependencies
import FouleeDomain
import Foundation
import Observation
import WidgetKit

/// Single source of truth for user-tunable settings. Reads/writes
/// `UserDefaults` synchronously on every mutation so SwiftUI stays
/// in sync without an explicit save call.
///
/// Initialiser takes an injectable `UserDefaults` so previews and tests
/// can use a clean suite without polluting the real defaults database.
///
/// With a `cloud` store, every setting but the onboarding flag follows the
/// user's other iPhones through iCloud (issue #616, `CloudSettingsSync`).
@Observable
final class UserPreferences {
    var activeDays: Set<Weekday> {
        didSet { save(activeDays.bitmask, forKey: PreferenceKeys.activeDays) }
    }
    var walkWindowStart: TimeOfDay {
        didSet { save(walkWindowStart.rawMinutes, forKey: PreferenceKeys.walkWindowStart) }
    }
    var walkWindowEnd: TimeOfDay {
        didSet { save(walkWindowEnd.rawMinutes, forKey: PreferenceKeys.walkWindowEnd) }
    }
    /// Whether the outing has a time slot at all (#929). Turning it off keeps
    /// `walkWindowStart` and `walkWindowEnd`, so turning it back on finds the
    /// same hours. Screens read `timeSlot`, not this flag.
    ///
    /// **Off for a new install, on for an existing one**, told apart like
    /// `hydrationEnabled`: see `init`.
    var timeSlotEnabled: Bool {
        didSet { save(timeSlotEnabled, forKey: PreferenceKeys.timeSlotEnabled) }
    }
    /// The hour of the evening reminder that replaces the slot's when there is
    /// none (#932): sent only on an active day whose goal is not reached yet.
    var eveningReminderTime: TimeOfDay {
        didSet { save(eveningReminderTime.rawMinutes, forKey: PreferenceKeys.eveningReminderTime) }
    }
    var minutesGoal: Int {
        didSet { save(minutesGoal, forKey: PreferenceKeys.minutesGoal) }
    }
    var stepsGoal: Int {
        didSet { save(stepsGoal, forKey: PreferenceKeys.stepsGoal) }
    }
    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: PreferenceKeys.hasCompletedOnboarding) }
    }
    var notificationsEnabled: Bool {
        didSet { save(notificationsEnabled, forKey: PreferenceKeys.notificationsEnabled) }
    }
    var themeMode: ThemeMode {
        didSet { save(themeMode.rawValue, forKey: PreferenceKeys.themeMode) }
    }
    /// What a shared session's picture shows of its route (#1237).
    var sharedRouteDisplay: SharedRouteDisplay {
        didSet { save(sharedRouteDisplay.rawValue, forKey: PreferenceKeys.sharedRouteDisplay) }
    }
    /// Hydration tracking. Intake is stored in Apple Health (`dietaryWater`);
    /// these only hold the goal and glass size.
    ///
    /// **On for a new install, untouched for an existing one** (issue #329).
    /// See `init` for how the two are told apart. Reminders stay opt-in.
    var hydrationEnabled: Bool {
        didSet { save(hydrationEnabled, forKey: PreferenceKeys.hydrationEnabled) }
    }
    var hydrationGoalML: Int {
        didSet { save(hydrationGoalML, forKey: PreferenceKeys.hydrationGoalML) }
    }
    var hydrationGlassML: Int {
        didSet { save(hydrationGlassML, forKey: PreferenceKeys.hydrationGlassML) }
    }
    var hydrationRemindersEnabled: Bool {
        didSet { save(hydrationRemindersEnabled, forKey: PreferenceKeys.hydrationRemindersEnabled) }
    }
    var hydrationWindowStart: TimeOfDay {
        didSet { save(hydrationWindowStart.rawMinutes, forKey: PreferenceKeys.hydrationWindowStart) }
    }
    var hydrationWindowEnd: TimeOfDay {
        didSet { save(hydrationWindowEnd.rawMinutes, forKey: PreferenceKeys.hydrationWindowEnd) }
    }
    var hydrationIntervalMinutes: Int {
        didSet { save(hydrationIntervalMinutes, forKey: PreferenceKeys.hydrationIntervalMinutes) }
    }
    var hydrationSnoozeMinutes: Int {
        didSet { save(hydrationSnoozeMinutes, forKey: PreferenceKeys.hydrationSnoozeMinutes) }
    }
    /// The sports the app proposes (issue #731). Defaults to walking so
    /// existing installs, which never wrote a choice, stay exactly where they
    /// are. The mode is written beside them, derived: see
    /// `FavoriteSportsPreference`.
    var favoriteSports: Set<SportID> {
        didSet {
            FavoriteSportsPreference.write(favoriteSports, to: defaults)
            save(ActivityMode(favorites: favoriteSports).rawValue, forKey: PreferenceKeys.activityMode)
        }
    }
    /// The sport of the latest outing started on this iPhone, or on the watch
    /// from here (#743): what « Démarrer » starts again. This iPhone's alone,
    /// never synced: a start is not a setting, and pushing every one through
    /// iCloud would re-send the whole set each outing.
    var lastSport: LastSport? {
        didSet {
            guard let lastSport, lastSport != oldValue else { return }
            LastSportPreference.write(lastSport, to: defaults)
        }
    }
    /// The favourite sports as the walk / run / both choice the onboarding and
    /// Settings offer.
    var activityMode: ActivityMode {
        get { ActivityMode(favorites: favoriteSports) }
        set { favoriteSports = newValue.favoriteSports }
    }
    /// The Monday and 1st-of-the-month recap notifications (issue #344). On
    /// unless turned off: the recap is the point of having one.
    var recapNotificationsEnabled: Bool {
        didSet { save(recapNotificationsEnabled, forKey: PreferenceKeys.recapNotificationsEnabled) }
    }
    /// The notification of an outing that landed from a watch or another
    /// app (issue #529). On unless turned off.
    var sessionNotificationsEnabled: Bool {
        didSet { save(sessionNotificationsEnabled, forKey: PreferenceKeys.sessionNotificationsEnabled) }
    }

    /// Whether a ride on the watch pauses at a stop (#843). On unless turned
    /// off; carried to the watch by `PhoneWatchSync`.
    var pausesRidesAtStops: Bool {
        didSet { save(pausesRidesAtStops, forKey: PreferenceKeys.pausesRidesAtStops) }
    }

    /// Whether the watch says each kilometre aloud (#1051). Off unless
    /// turned on; carried to the watch by `PhoneWatchSync`.
    var announcesKilometres: Bool {
        didSet { save(announcesKilometres, forKey: PreferenceKeys.announcesKilometres) }
    }

    /// « Masquer les chiffres » (#717): the widgets and the Live Activity hide
    /// their figures while the iPhone is locked. Off unless turned on. In the
    /// app group, where the widgets read it, and never synced: a Lock Screen
    /// is this iPhone's. See `LockScreenPrivacy`.
    var hidesFiguresWhenLocked: Bool {
        didSet {
            guard hidesFiguresWhenLocked != oldValue else { return }
            LockScreenPrivacy.write(hidesFiguresWhenLocked, to: appGroup)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// The hidden recorder of #727: seven taps on the version, in À propos.
    /// This iPhone's alone, never synced — a trace is wanted from one wrist.
    var recordsDetectionTraces: Bool {
        didSet { defaults.set(recordsDetectionTraces, forKey: DetectionTrace.recordingSettingKey) }
    }

    @ObservationIgnored
    /// Read by the reminder schedulers for what this device has seen
    /// (`NotificationPromptGate`).
    let defaults: UserDefaults
    @ObservationIgnored
    private let cloud: SettingsKeyValueStore?
    /// Where the settings the widgets read are kept: the app group in the
    /// app, `defaults` in a test or a preview.
    @ObservationIgnored
    private let appGroup: UserDefaults
    /// Set while a set pulled from iCloud is applied, so that applying it is
    /// not taken for a change made here and sent back with a newer stamp.
    @ObservationIgnored
    private var isApplyingCloud = false
    @ObservationIgnored
    @Dependency(\.date) private var date
    @ObservationIgnored
    @Dependency(\.outingMerges) private var outingMerges

    init(defaults: UserDefaults = .standard, cloud: SettingsKeyValueStore? = nil, appGroup: UserDefaults? = nil) {
        self.defaults = defaults
        self.cloud = cloud
        self.appGroup = appGroup ?? defaults
        self.hidesFiguresWhenLocked = LockScreenPrivacy.hidesFigures(in: appGroup ?? defaults)
        let rawDays = defaults.object(forKey: PreferenceKeys.activeDays) as? Int
        self.activeDays = rawDays.map(Set<Weekday>.init(bitmask:)) ?? Weekday.workWeek
        let walkWindowStart = Self.storedTime(PreferenceKeys.walkWindowStart, in: defaults) ?? .middayWindowStart
        self.walkWindowStart = walkWindowStart
        self.walkWindowEnd = Self.validWindowEnd(
            Self.storedTime(PreferenceKeys.walkWindowEnd, in: defaults) ?? .middayWindowEnd,
            after: walkWindowStart,
            key: PreferenceKeys.walkWindowEnd,
            in: defaults
        )
        self.eveningReminderTime = Self.eveningReminderTime(in: defaults)
        self.minutesGoal = (defaults.object(forKey: PreferenceKeys.minutesGoal) as? Int) ?? DailyGoals.Defaults.minutes
        self.stepsGoal = (defaults.object(forKey: PreferenceKeys.stepsGoal) as? Int) ?? DailyGoals.Defaults.steps
        let hasCompletedOnboarding = defaults.bool(forKey: PreferenceKeys.hasCompletedOnboarding)
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.timeSlotEnabled = Self.timeSlotEnabled(in: defaults, hasCompletedOnboarding: hasCompletedOnboarding)
        self.notificationsEnabled = (defaults.object(forKey: PreferenceKeys.notificationsEnabled) as? Bool) ?? true
        self.themeMode = defaults.string(forKey: PreferenceKeys.themeMode).flatMap(ThemeMode.init(rawValue:)) ?? .system
        self.sharedRouteDisplay = SharedRouteDisplay.stored(in: defaults)
        // A new install starts with hydration on (issue #329); one that has
        // already been through onboarding keeps what it had — off — whether or
        // not its owner ever touched the toggle. « Never written » alone cannot
        // tell the two apart, the onboarding flag can.
        //
        // Written straight away, not just read: once onboarding completes, the
        // same rule would otherwise read the missing key as « existing
        // install » on the next launch, and switch it back off.
        if defaults.object(forKey: PreferenceKeys.hydrationEnabled) == nil, !hasCompletedOnboarding {
            defaults.set(true, forKey: PreferenceKeys.hydrationEnabled)
        }
        self.hydrationEnabled = defaults.bool(forKey: PreferenceKeys.hydrationEnabled)
        self.hydrationGoalML = (defaults.object(forKey: PreferenceKeys.hydrationGoalML) as? Int) ?? DailyGoals.Defaults.waterML
        self.hydrationGlassML = (defaults.object(forKey: PreferenceKeys.hydrationGlassML) as? Int) ?? DailyGoals.Defaults.glassML
        self.hydrationRemindersEnabled = defaults.bool(forKey: PreferenceKeys.hydrationRemindersEnabled)
        let hydrationWindowStart = Self.storedTime(PreferenceKeys.hydrationWindowStart, in: defaults) ?? TimeOfDay(rawMinutes: 9 * 60)
        self.hydrationWindowStart = hydrationWindowStart
        self.hydrationWindowEnd = Self.validWindowEnd(
            Self.storedTime(PreferenceKeys.hydrationWindowEnd, in: defaults) ?? TimeOfDay(rawMinutes: 21 * 60),
            after: hydrationWindowStart,
            key: PreferenceKeys.hydrationWindowEnd,
            in: defaults
        )
        self.hydrationIntervalMinutes = (defaults.object(forKey: PreferenceKeys.hydrationIntervalMinutes) as? Int) ?? 120
        self.hydrationSnoozeMinutes = (defaults.object(forKey: PreferenceKeys.hydrationSnoozeMinutes) as? Int) ?? 15
        FavoriteSportsPreference.migrate(defaults)
        self.favoriteSports = FavoriteSportsPreference.favoriteSports(in: defaults)
        self.lastSport = LastSportPreference.read(from: defaults)
        self.recapNotificationsEnabled = (defaults.object(forKey: PreferenceKeys.recapNotificationsEnabled) as? Bool) ?? true
        self.sessionNotificationsEnabled = SessionNotifier.isEnabled(defaults)
        self.pausesRidesAtStops = Self.pausesRidesAtStops(in: defaults)
        self.announcesKilometres = defaults.bool(forKey: PreferenceKeys.announcesKilometres)
        self.recordsDetectionTraces = defaults.bool(forKey: DetectionTrace.recordingSettingKey)
    }
}

nonisolated extension UserPreferences {
    static let pausesRidesAtStopsKey = "preferences.pausesRidesAtStops"
    static let announcesKilometresKey = "preferences.announcesKilometres"
    static let timeSlotEnabledKey = "preferences.timeSlotEnabled"
    static let notificationsEnabledKey = "preferences.notificationsEnabled"
    static let eveningReminderTimeKey = "preferences.eveningReminderTime"
    static let defaultEveningReminderTime = TimeOfDay(hour: 18, minute: 0)

    static func eveningReminderTime(in defaults: UserDefaults) -> TimeOfDay {
        // A value out of the day (a damaged synced setting) falls back.
        guard let raw = defaults.object(forKey: eveningReminderTimeKey) as? Int, (0..<24 * 60).contains(raw) else {
            return defaultEveningReminderTime
        }
        return TimeOfDay(rawMinutes: raw)
    }

    /// The evening reminder as a background wake reads it (#932): its hour
    /// when it is on — reminders on, no time slot — else `nil`. Same keys and
    /// fallbacks as `init`; a missing slot flag is an install from before it,
    /// which has a slot.
    static func eveningReminderTime(ifOnIn defaults: UserDefaults) -> TimeOfDay? {
        let remindersOn = (defaults.object(forKey: notificationsEnabledKey) as? Bool) ?? true
        let hasSlot = (defaults.object(forKey: timeSlotEnabledKey) as? Bool) ?? true
        guard remindersOn, !hasSlot else { return nil }
        return eveningReminderTime(in: defaults)
    }

    /// The auto-pause switch as stored, on when never set (#843). Read by
    /// `PhoneWatchSync` too, off the main actor.
    static func pausesRidesAtStops(in defaults: UserDefaults) -> Bool {
        (defaults.object(forKey: pausesRidesAtStopsKey) as? Bool) ?? true
    }
}

extension UserPreferences {
    /// The outing's time slot, `nil` when there is none (#929): the one value
    /// the screens and the reminders read.
    ///
    /// Never inverted, even for the instant between setting a new start and
    /// its end: the end is read through `TimeOfDay.validEnd`.
    var timeSlot: ClosedRange<TimeOfDay>? {
        guard timeSlotEnabled else { return nil }
        return walkWindowStart...TimeOfDay.validEnd(walkWindowEnd, after: walkWindowStart)
    }

    /// Remembers `activity` as the sport « Démarrer » starts next (#743).
    func recordStart(of activity: SessionActivity) {
        lastSport = LastSport(activity, at: date.now)
    }

    /// Picks up the last sport the watch sent, which `PhoneWatchSync` kept in
    /// the defaults when it was the newer (#830).
    func reloadLastSport() {
        lastSport = LastSportPreference.newest(lastSport, in: defaults)
    }

    /// Brings in what another iPhone changed: at launch and each time iCloud
    /// reports a change. Sends this one's settings instead when they are the
    /// newer.
    func syncWithCloud() {
        guard let cloud else { return }
        let outcome = CloudSettingsSync.reconcile(
            PreferenceKeys.synced,
            local: defaults,
            cloud: cloud,
            seeds: hasCompletedOnboarding
        )
        if outcome == .pulled { reload() }
    }

    /// Réglages › À propos › Réinitialiser (issue #618): every setting back to its
    /// default and every outing merge undone, on this iPhone and, through
    /// iCloud, on the others; then the onboarding again, on this iPhone only.
    /// Nothing in Santé is touched.
    func reset() {
        if let cloud {
            CloudSettingsSync.reset(PreferenceKeys.synced, local: defaults, cloud: cloud, now: date.now)
        } else {
            for key in PreferenceKeys.synced { defaults.removeObject(forKey: key) }
        }
        outingMerges.write([])
        hidesFiguresWhenLocked = false
        // Before the reload: a new install's defaults, hydration on included.
        defaults.removeObject(forKey: PreferenceKeys.hasCompletedOnboarding)
        reload()
        hasCompletedOnboarding = false
    }

    private func save(_ value: Any, forKey key: String) {
        defaults.set(value, forKey: key)
        guard let cloud, !isApplyingCloud else { return }
        CloudSettingsSync.localDidChange(PreferenceKeys.synced, local: defaults, cloud: cloud, now: date.now)
    }

    /// Reads the synced settings back from the defaults, through `init` so
    /// that the fallbacks and repairs are the same as at launch.
    private func reload() {
        isApplyingCloud = true
        defer { isApplyingCloud = false }
        let fresh = UserPreferences(defaults: defaults, appGroup: appGroup)
        activeDays = fresh.activeDays
        walkWindowStart = fresh.walkWindowStart
        walkWindowEnd = fresh.walkWindowEnd
        timeSlotEnabled = fresh.timeSlotEnabled
        eveningReminderTime = fresh.eveningReminderTime
        minutesGoal = fresh.minutesGoal
        stepsGoal = fresh.stepsGoal
        notificationsEnabled = fresh.notificationsEnabled
        themeMode = fresh.themeMode
        sharedRouteDisplay = fresh.sharedRouteDisplay
        hydrationEnabled = fresh.hydrationEnabled
        hydrationGoalML = fresh.hydrationGoalML
        hydrationGlassML = fresh.hydrationGlassML
        hydrationRemindersEnabled = fresh.hydrationRemindersEnabled
        hydrationWindowStart = fresh.hydrationWindowStart
        hydrationWindowEnd = fresh.hydrationWindowEnd
        hydrationIntervalMinutes = fresh.hydrationIntervalMinutes
        hydrationSnoozeMinutes = fresh.hydrationSnoozeMinutes
        favoriteSports = fresh.favoriteSports
        recapNotificationsEnabled = fresh.recapNotificationsEnabled
        sessionNotificationsEnabled = fresh.sessionNotificationsEnabled
        pausesRidesAtStops = fresh.pausesRidesAtStops
        announcesKilometres = fresh.announcesKilometres
    }

    /// A new install starts without a time slot (#929); one that finished
    /// onboarding before the flag existed keeps the slot it always had.
    /// Written straight away for a new install, as for hydration, so that
    /// completing onboarding does not turn the missing key into « existing
    /// install » on the next launch.
    private static func timeSlotEnabled(in defaults: UserDefaults, hasCompletedOnboarding: Bool) -> Bool {
        if defaults.object(forKey: PreferenceKeys.timeSlotEnabled) == nil, !hasCompletedOnboarding {
            defaults.set(false, forKey: PreferenceKeys.timeSlotEnabled)
        }
        return (defaults.object(forKey: PreferenceKeys.timeSlotEnabled) as? Bool) ?? true
    }

    /// A time of day as stored, `nil` when it never was.
    private static func storedTime(_ key: String, in defaults: UserDefaults) -> TimeOfDay? {
        (defaults.object(forKey: key) as? Int).map(TimeOfDay.init(rawMinutes:))
    }

    /// A stored window end, corrected when it falls before its start (#395) —
    /// a value written before the pickers were bounded. The fix is written
    /// back, so the reminder schedulers, which read the defaults directly,
    /// see the same window as the screens.
    private static func validWindowEnd(
        _ end: TimeOfDay,
        after start: TimeOfDay,
        key: String,
        in defaults: UserDefaults
    ) -> TimeOfDay {
        let valid = TimeOfDay.validEnd(end, after: start)
        if valid != end { defaults.set(valid.rawMinutes, forKey: key) }
        return valid
    }
}

/// Every key the settings are stored under, for the readers outside this
/// type that cannot wait for it (#790): notifications, background wakes.
nonisolated enum PreferenceKeys {
    /// The minutes goal, read straight from the defaults: a wake in the
    /// background mounts no UI, so the `UserPreferences` the screens share
    /// does not exist on that path.
    static var storedMinutesGoal: Int {
        UserDefaults.standard.object(forKey: minutesGoal) as? Int ?? DailyGoals.Defaults.minutes
    }

    static let activeDays = "preferences.activeDays"
    static let walkWindowStart = "preferences.walkWindowStart"
    static let walkWindowEnd = "preferences.walkWindowEnd"
    static let timeSlotEnabled = UserPreferences.timeSlotEnabledKey
    static let eveningReminderTime = UserPreferences.eveningReminderTimeKey
    static let minutesGoal = "preferences.minutesGoal"
    static let stepsGoal = "preferences.stepsGoal"
    static let hasCompletedOnboarding = "preferences.hasCompletedOnboarding"
    static let notificationsEnabled = UserPreferences.notificationsEnabledKey
    static let themeMode = "preferences.themeMode"
    static let sharedRouteDisplay = "preferences.sharedRouteDisplay"
    static let hydrationEnabled = "preferences.hydrationEnabled"
    static let hydrationGoalML = "preferences.hydrationGoalML"
    static let hydrationGlassML = "preferences.hydrationGlassML"
    static let hydrationRemindersEnabled = "preferences.hydrationRemindersEnabled"
    static let hydrationWindowStart = "preferences.hydrationWindowStart"
    static let hydrationWindowEnd = "preferences.hydrationWindowEnd"
    static let hydrationIntervalMinutes = "preferences.hydrationIntervalMinutes"
    static let hydrationSnoozeMinutes = "preferences.hydrationSnoozeMinutes"
    static let activityMode = FavoriteSportsPreference.modeKey
    static let favoriteSports = FavoriteSportsPreference.key
    static let schemaVersion = FavoriteSportsPreference.schemaVersionKey
    static let recapNotificationsEnabled = "preferences.recapNotificationsEnabled"
    static let sessionNotificationsEnabled = SessionNotifier.enabledKey
    static let pausesRidesAtStops = UserPreferences.pausesRidesAtStopsKey
    static let announcesKilometres = UserPreferences.announcesKilometresKey

    /// Everything iCloud carries: all but the onboarding flag, which says
    /// what this iPhone has been through, not what its owner chose.
    static let synced = [
        activeDays, walkWindowStart, walkWindowEnd, timeSlotEnabled, eveningReminderTime,
        minutesGoal, stepsGoal,
        notificationsEnabled, themeMode, sharedRouteDisplay, hydrationEnabled, hydrationGoalML,
        hydrationGlassML, hydrationRemindersEnabled, hydrationWindowStart,
        hydrationWindowEnd, hydrationIntervalMinutes, hydrationSnoozeMinutes,
        activityMode, favoriteSports, schemaVersion, recapNotificationsEnabled,
        sessionNotificationsEnabled, pausesRidesAtStops, announcesKilometres,
    ]
}
