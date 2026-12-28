import FouleeDomain
import Foundation

/// Every setting at one instant, as a plain value: what `UserPreferences`
/// shows the screens, and what a background wake reads, with no preferences
/// object and no main actor.
///
/// A setting is a property here, whose value is its default, and a row in
/// `fields`. Nothing else names it: the read, the write, iCloud and the
/// watch's payload follow the row.
nonisolated struct PreferencesSnapshot: Equatable, Sendable {
    var hasCompletedOnboarding = false
    var activeDays = Weekday.workWeek
    /// The pauses of the streak (#753), the one under way included.
    var streakPauses: [StreakPause] = []
    /// The last day « Tu étais en pause ? » was answered « Non » for.
    var streakGapAnswered: CalendarDay?
    var walkWindowStart = TimeOfDay.middayWindowStart
    var walkWindowEnd = TimeOfDay.middayWindowEnd
    /// Whether the outing has a time slot at all (#929). Turning it off keeps
    /// `walkWindowStart` and `walkWindowEnd`, so turning it back on finds the
    /// same hours. Screens read `timeSlot`, not this flag.
    ///
    /// Off for a new install, on for one set up before the switch existed.
    var timeSlotEnabled = false
    /// The hour of the evening reminder that replaces the slot's when there is
    /// none (#932): sent only on an active day whose goal is not reached yet.
    var eveningReminderTime = TimeOfDay(hour: 18, minute: 0)
    var minutesGoal = DailyGoals.Defaults.minutes
    var stepsGoal = DailyGoals.Defaults.steps
    var notificationsEnabled = true
    var themeMode = ThemeMode.system
    /// What a shared session's picture shows of its route (#1237).
    var sharedRouteDisplay = SharedRouteDisplay.fullMap
    /// Hydration tracking. Intake is stored in Apple Health (`dietaryWater`);
    /// these only hold the goal and glass size.
    ///
    /// On for a new install (issue #329), off for one set up before it and
    /// whose owner never touched the switch. Reminders stay opt-in.
    var hydrationEnabled = true
    var hydrationGoalML = DailyGoals.Defaults.waterML
    var hydrationGlassML = DailyGoals.Defaults.glassML
    var hydrationRemindersEnabled = false
    var hydrationWindowStart = TimeOfDay(hour: 9, minute: 0)
    var hydrationWindowEnd = TimeOfDay(hour: 21, minute: 0)
    var hydrationIntervalMinutes = 120
    var hydrationSnoozeMinutes = 15
    /// The sports the app proposes (issue #731). Walking for an install that
    /// never chose. The mode is written beside them, derived: see
    /// `FavoriteSportsPreference`.
    var favoriteSports: Set<SportID> = [.walking]
    /// The Monday and 1st-of-the-month recap notifications (issue #344).
    var recapNotificationsEnabled = true
    /// The notification of an outing that landed from a watch or another
    /// app (issue #529).
    var sessionNotificationsEnabled = true
    /// Whether a ride on the watch pauses at a stop (#843).
    var pausesRidesAtStops = true
    /// Whether the watch says each kilometre aloud (#1051).
    var announcesKilometres = false
    /// The hidden recorder of #727: seven taps on the version, in À propos.
    /// This iPhone's alone: a trace is wanted from one wrist.
    var recordsDetectionTraces = false
}

nonisolated extension PreferencesSnapshot {
    /// The table of settings. The onboarding flag comes first: two defaults
    /// are read from it.
    ///
    /// The bounds are those of each setting's control in Réglages. They bound
    /// what another iPhone sent (`hydrationIntervalMinutes = 1` would ask for
    /// 721 notifications), never what this iPhone stored itself.
    static let fields: [PreferenceField] = [
        // What this iPhone has been through, not what its owner chose.
        .field(\.hasCompletedOnboarding, PreferenceKeys.hasCompletedOnboarding, .flag, synced: false),
        .field(\.activeDays, PreferenceKeys.activeDays, .days),
        .field(\.streakPauses, PreferenceKeys.streakPauses, .pauses),
        .field(\.streakGapAnswered, PreferenceKeys.streakGapAnswered, .day),
        .field(\.walkWindowStart, PreferenceKeys.walkWindowStart, .time),
        .field(\.walkWindowEnd, PreferenceKeys.walkWindowEnd, .time),
        .field(\.timeSlotEnabled, PreferenceKeys.timeSlotEnabled, .boolean) { $0 },
        .field(\.eveningReminderTime, PreferenceKeys.eveningReminderTime, .timeWithinDay),
        .field(\.minutesGoal, PreferenceKeys.minutesGoal, .integer(in: 10...60)),
        .field(\.stepsGoal, PreferenceKeys.stepsGoal, .integer(in: 2_000...15_000)),
        .field(\.notificationsEnabled, PreferenceKeys.notificationsEnabled, .boolean),
        .field(\.themeMode, PreferenceKeys.themeMode, .choice),
        .field(\.sharedRouteDisplay, PreferenceKeys.sharedRouteDisplay, .choice),
        .field(\.hydrationEnabled, PreferenceKeys.hydrationEnabled, .flag) { !$0 },
        .field(\.hydrationGoalML, PreferenceKeys.hydrationGoalML, .integer(in: HydrationMath.goalRange)),
        .field(\.hydrationGlassML, PreferenceKeys.hydrationGlassML, .integer(in: HydrationMath.glassRange)),
        .field(\.hydrationRemindersEnabled, PreferenceKeys.hydrationRemindersEnabled, .flag),
        .field(\.hydrationWindowStart, PreferenceKeys.hydrationWindowStart, .time),
        .field(\.hydrationWindowEnd, PreferenceKeys.hydrationWindowEnd, .time),
        .field(\.hydrationIntervalMinutes, PreferenceKeys.hydrationIntervalMinutes, .integer(in: 20...240)),
        .field(\.hydrationSnoozeMinutes, PreferenceKeys.hydrationSnoozeMinutes, .integer(in: 5...60)),
        favoriteSportsField,
        .field(\.recapNotificationsEnabled, PreferenceKeys.recapNotificationsEnabled, .boolean),
        .field(\.sessionNotificationsEnabled, PreferenceKeys.sessionNotificationsEnabled, .boolean),
        .field(\.pausesRidesAtStops, PreferenceKeys.pausesRidesAtStops, .boolean, watch: \WatchSyncPayload.pausesRidesAtStops),
        .field(\.announcesKilometres, PreferenceKeys.announcesKilometres, .flag, watch: \WatchSyncPayload.announcesKilometres),
        .field(
            \.recordsDetectionTraces,
            DetectionTrace.recordingSettingKey,
            .flag,
            synced: false,
            watch: \WatchSyncPayload.recordsDetectionTraces
        ),
    ]

    /// The favourite sports: an array under their key, the mode older builds
    /// read written beside it, and the layout's version, which iCloud carries
    /// with them.
    private static let favoriteSportsField = PreferenceField.custom(
        \.favoriteSports,
        PreferenceKeys.favoriteSports,
        cloud: [
            CloudField(key: PreferenceKeys.favoriteSports) { $0 as? [String] },
            CloudField(key: PreferenceKeys.activityMode) { ($0 as? String).flatMap(ActivityMode.init(rawValue:))?.rawValue },
            CloudField(key: PreferenceKeys.schemaVersion) { ($0 as? Int).flatMap { $0 >= 0 ? $0 : nil } },
        ],
        read: { defaults, snapshot in
            snapshot.favoriteSports = FavoriteSportsPreference.resolvedFavoriteSports(in: defaults)
        },
        write: { snapshot, store in
            FavoriteSportsPreference.write(snapshot.favoriteSports, to: store)
            store.set(snapshot.activityMode.rawValue, forKey: PreferenceKeys.activityMode)
        }
    )

    /// Everything iCloud carries: all but what is this iPhone's alone.
    static let cloudFields = fields.flatMap(\.cloud)

    /// The settings as `defaults` holds them. Reads only: a window that ends
    /// before it starts (#395, a value from before the pickers were bounded)
    /// is corrected in the value, for the screens and the wakes alike, and
    /// the stored one is left as it is.
    init(defaults: UserDefaults) {
        self.init()
        for field in Self.fields { field.read(defaults, &self) }
        walkWindowEnd = TimeOfDay.validEnd(walkWindowEnd, after: walkWindowStart)
        hydrationWindowEnd = TimeOfDay.validEnd(hydrationWindowEnd, after: hydrationWindowStart)
    }

    /// The settings of the app itself, for a reader with no preferences
    /// object: a background wake, a notification's action.
    static var stored: PreferencesSnapshot { PreferencesSnapshot(defaults: .standard) }

    /// The favourite sports as the walk / run / both choice the onboarding,
    /// Réglages and an older watch speak in.
    var activityMode: ActivityMode { ActivityMode(favorites: favoriteSports) }

    /// The outing's time slot, `nil` when there is none (#929): the one value
    /// the screens and the reminders read.
    ///
    /// Never inverted, even for the instant between setting a new start and
    /// its end: the end is read through `TimeOfDay.validEnd`.
    var timeSlot: ClosedRange<TimeOfDay>? {
        guard timeSlotEnabled else { return nil }
        return walkWindowStart...TimeOfDay.validEnd(walkWindowEnd, after: walkWindowStart)
    }

    /// The evening reminder's hour when it is on (#932): reminders on and no
    /// time slot. Else `nil`.
    var eveningReminder: TimeOfDay? {
        notificationsEnabled && !timeSlotEnabled ? eveningReminderTime : nil
    }

    /// The value iCloud holds for each of its keys when these settings are
    /// sent: always a value, the defaults included. With `local`, a favourite
    /// sport only a newer build knows stays in the array.
    func cloudValues(keeping local: SettingsKeyValueStore? = nil) -> [String: Any] {
        let store = DictionaryKeyValueStore()
        if let sports = local?.object(forKey: PreferenceKeys.favoriteSports) {
            store.set(sports, forKey: PreferenceKeys.favoriteSports)
        }
        for field in Self.fields where !field.cloud.isEmpty { field.write(self, store) }
        store.set(FavoriteSportsPreference.schemaVersion, forKey: PreferenceKeys.schemaVersion)
        return store.values
    }

    /// Stamps the settings the watch reads and no payload producer carries.
    /// Whatever sends the payload, the watch keeps hearing them, and a
    /// setting whose row names the payload travels without another line.
    func stampWatchSettings(on payload: inout WatchSyncPayload) {
        for field in Self.fields { field.stampOnWatch?(self, &payload) }
    }

    /// The same settings alone, as one value: Réglages resends the payload
    /// when it changes.
    var watchSettings: WatchSyncPayload {
        var payload = WatchSyncPayload(streak: 0, minutesGoal: 0, stepsGoal: 0)
        stampWatchSettings(on: &payload)
        return payload
    }
}

/// Every key the settings are stored under.
nonisolated enum PreferenceKeys {
    static let activeDays = "preferences.activeDays"
    static let streakPauses = "preferences.streakPauses"
    static let streakGapAnswered = "preferences.streakGapAnswered"
    static let walkWindowStart = "preferences.walkWindowStart"
    static let walkWindowEnd = "preferences.walkWindowEnd"
    static let timeSlotEnabled = "preferences.timeSlotEnabled"
    static let eveningReminderTime = "preferences.eveningReminderTime"
    static let minutesGoal = "preferences.minutesGoal"
    static let stepsGoal = "preferences.stepsGoal"
    static let hasCompletedOnboarding = "preferences.hasCompletedOnboarding"
    static let notificationsEnabled = "preferences.notificationsEnabled"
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
    static let sessionNotificationsEnabled = "preferences.sessionNotificationsEnabled"
    static let pausesRidesAtStops = "preferences.pausesRidesAtStops"
    static let announcesKilometres = "preferences.announcesKilometres"

    /// The keys iCloud carries.
    static var synced: [String] { PreferencesSnapshot.cloudFields.map(\.key) }
}
