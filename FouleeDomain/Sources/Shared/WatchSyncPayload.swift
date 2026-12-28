import Foundation

/// What the phone pushes to the Watch. The streak is computed on the phone —
/// the single source of truth — because the watch's local HealthKit only keeps
/// a few days of history, so recomputing there undercounts long streaks. The
/// goals ride along for the watch UI. Sent via WatchConnectivity application
/// context; persisted on the watch so it survives relaunches.
nonisolated public struct WatchSyncPayload: Codable, Equatable, Sendable {
    public var streak: Int
    /// The streak runs back to the first day Santé shares (#1149): at least
    /// that long. False from an iPhone before it.
    public var streakIsAtLeast: Bool
    public var minutesGoal: Int
    public var stepsGoal: Int
    // Hydration: whether the feature is on, and the goal / glass size so the
    // watch can show the same card.
    public var hydrationEnabled: Bool
    public var hydrationGoalML: Int
    public var hydrationGlassML: Int
    /// The delay of « Rappelle-moi dans 15 min », the same on the wrist as on
    /// the iPhone (#1068); 15 for a payload from an iPhone older than it.
    public var hydrationSnoozeMinutes: Int
    /// The user's walk/run choice. The watch has no settings screen of its
    /// own, so this is the only way it can know what to stamp a session with
    /// (issue #223) — without it every watch session stays a walk, whatever
    /// the phone is set to. Both producers push it, including the background
    /// one: a payload that defaulted it would silently reset the watch to
    /// walking on the first Health wake.
    ///
    /// Kept for a watch older than #831, which reads the favourites from it.
    public var activityMode: ActivityMode
    /// The favourite sports (#831), which the mode cannot all name: it turns
    /// any sport but walking and running into walking. `nil` from an iPhone
    /// older than #831, or from a background wake before the first launch
    /// migrated the preferences.
    public var favoriteSports: Set<SportID>?
    /// The iPhone's last sport (#743). The watch starts the newer of this one
    /// and its own. Both producers push it, for the same reason as the mode.
    public var lastSport: LastSport?
    /// Whether the watch records each outing's sensors for the detection
    /// tests (#727): a hidden switch on the iPhone, off for everyone else.
    public var recordsDetectionTraces: Bool
    /// Whether a ride on the watch pauses at a stop and resumes on the move
    /// (#843). On unless turned off in Réglages, and on for a payload from an
    /// iPhone older than the switch.
    public var pausesRidesAtStops: Bool
    /// Whether the watch says each kilometre aloud (#1051). Off unless turned
    /// on in Réglages, and off for a payload from an iPhone older than it.
    public var announcesKilometres: Bool
    /// The days the user moves on, which tell a streak in danger from a rest
    /// day (#758); `nil` from an iPhone before it, whose streak is never
    /// said to be in danger.
    public var activeDays: Set<Weekday>?
    /// The pause under way or about to start (#753), `nil` without one or from
    /// a build before it. The day's goal reached ends it.
    public var pause: StreakPause?
    /// The start of the last day the iPhone saw the minutes goal met, `nil`
    /// when that is not today: the watch's own Santé may miss some of them.
    public var goalMetOn: Date?

    /// The goals the watch uses until the iPhone has synced its own.
    public static let defaultStepsGoal = DailyGoals.Defaults.steps
    public static let defaultMinutesGoal = DailyGoals.Defaults.minutes

    public init(
        streak: Int,
        minutesGoal: Int,
        stepsGoal: Int,
        hydrationEnabled: Bool = false,
        hydrationGoalML: Int = DailyGoals.Defaults.waterML,
        hydrationGlassML: Int = 250,
        hydrationSnoozeMinutes: Int = 15,
        activityMode: ActivityMode = .walking,
        favoriteSports: Set<SportID>? = nil,
        lastSport: LastSport? = nil,
        recordsDetectionTraces: Bool = false,
        pausesRidesAtStops: Bool = true,
        announcesKilometres: Bool = false,
        streakIsAtLeast: Bool = false,
        activeDays: Set<Weekday>? = nil,
        pause: StreakPause? = nil,
        goalMetOn: Date? = nil
    ) {
        self.streak = streak
        self.streakIsAtLeast = streakIsAtLeast
        self.minutesGoal = minutesGoal
        self.stepsGoal = stepsGoal
        self.hydrationEnabled = hydrationEnabled
        self.hydrationGoalML = hydrationGoalML
        self.hydrationGlassML = hydrationGlassML
        self.hydrationSnoozeMinutes = hydrationSnoozeMinutes
        self.activityMode = activityMode
        self.favoriteSports = favoriteSports
        self.lastSport = lastSport
        self.recordsDetectionTraces = recordsDetectionTraces
        self.pausesRidesAtStops = pausesRidesAtStops
        self.announcesKilometres = announcesKilometres
        self.activeDays = activeDays
        self.pause = pause
        self.goalMetOn = goalMetOn
    }

    // Tolerant decoding: payloads written before hydration (or before the
    // activity mode) shipped lack those keys — fall back to defaults instead
    // of failing the whole decode (which would briefly blank the streak after
    // an update).
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        streak = try container.decode(Int.self, forKey: .streak)
        streakIsAtLeast = try container.decodeIfPresent(Bool.self, forKey: .streakIsAtLeast) ?? false
        minutesGoal = try container.decode(Int.self, forKey: .minutesGoal)
        stepsGoal = try container.decode(Int.self, forKey: .stepsGoal)
        hydrationEnabled = try container.decodeIfPresent(Bool.self, forKey: .hydrationEnabled) ?? false
        hydrationGoalML = try container.decodeIfPresent(Int.self, forKey: .hydrationGoalML) ?? DailyGoals.Defaults.waterML
        hydrationGlassML = try container.decodeIfPresent(Int.self, forKey: .hydrationGlassML) ?? DailyGoals.Defaults.glassML
        // A delay out of any sane range would crash the snooze's trigger.
        hydrationSnoozeMinutes = try container.decodeIfPresent(Int.self, forKey: .hydrationSnoozeMinutes)
            .flatMap { (1...240).contains($0) ? $0 : nil } ?? 15
        activityMode = try container.decodeIfPresent(ActivityMode.self, forKey: .activityMode) ?? .walking
        // A sport only a newer build of the iPhone knows is skipped; none
        // left reads as absent, and the mode stands for the favourites.
        let sports = (try? container.decodeIfPresent([String].self, forKey: .favoriteSports))?
            .compactMap(SportID.init(rawValue:))
        favoriteSports = sports.flatMap { $0.isEmpty ? nil : Set($0) }
        // A sport only a newer build of the iPhone knows reads as none.
        lastSport = try? container.decodeIfPresent(LastSport.self, forKey: .lastSport)
        recordsDetectionTraces = try container.decodeIfPresent(Bool.self, forKey: .recordsDetectionTraces) ?? false
        pausesRidesAtStops = try container.decodeIfPresent(Bool.self, forKey: .pausesRidesAtStops) ?? true
        announcesKilometres = try container.decodeIfPresent(Bool.self, forKey: .announcesKilometres) ?? false
        activeDays = try? container.decodeIfPresent(Set<Weekday>.self, forKey: .activeDays)
        pause = try? container.decodeIfPresent(StreakPause.self, forKey: .pause)
        goalMetOn = try? container.decodeIfPresent(Date.self, forKey: .goalMetOn)
    }
}

nonisolated public extension WatchSyncPayload {
    /// The favourite sports the watch offers first: the ones sent, or the
    /// mode's for a payload without them.
    var favorites: Set<SportID> {
        favoriteSports ?? activityMode.favoriteSports
    }
}

/// Watch-side persistence of the last payload received from the phone. Stored
/// in the shared app group so both the watch app (which writes it on receipt)
/// and the watch widget extension (a separate process) read the same value.
nonisolated public enum WatchSyncStore {
    private static let key = "watch.sync.payload"
    private static let suiteName = "group.com.eno33.foulee"

    /// Not private: it is the default every call site below binds, and the
    /// value a caller that owns its own default argument has to name to keep
    /// production behaviour (see `WatchRootView.sportChoice`).
    public static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    // The `defaults` parameter is a test seam: production call sites rely on
    // the default (the app-group suite); tests inject an isolated suite.
    public static func write(_ payload: WatchSyncPayload, to defaults: UserDefaults = Self.sharedDefaults) {
        defaults.setEncoded(payload, forKey: key)
    }

    /// Keeps `payload` unless it is the one already kept (#1039): `false`
    /// when nothing changed, so nothing is notified or reloaded. The iPhone
    /// resends its whole context at every change of its own.
    @discardableResult
    public static func keep(_ payload: WatchSyncPayload, in defaults: UserDefaults = Self.sharedDefaults) -> Bool {
        guard read(from: defaults) != payload else { return false }
        write(payload, to: defaults)
        return true
    }

    public static func read(from defaults: UserDefaults = Self.sharedDefaults) -> WatchSyncPayload? {
        defaults.decoded(WatchSyncPayload.self, forKey: key)
    }
}
