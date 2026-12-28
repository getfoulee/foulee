import Foundation

/// Today's progress, shared with the iOS widgets through the app group.
///
/// Widgets can't read HealthKit while the phone is locked (the store is
/// encrypted), so a widget that queries HealthKit directly shows 0 on the Lock
/// Screen. Instead the app — which already has the data — writes this snapshot
/// whenever it refreshes, and the widgets read it. The app-group container is
/// readable from the widget process and stays available after the first unlock,
/// so the Lock Screen keeps showing the last known values.
nonisolated public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var steps: Int
    public var stepsGoal: Int
    public var minutes: Int
    public var minutesGoal: Int
    public var distanceKm: Double
    public var calories: Int
    public var streak: Int
    /// The streak runs back to the first day Santé shares (#1149): at least
    /// that long. False from a build before it.
    public var streakIsAtLeast: Bool
    // Hydration (added after 1.18 — tolerant decoding below keeps snapshots
    // written by older builds readable, so widgets never blank on update).
    public var waterML: Int
    public var waterGoalML: Int
    public var hydrationEnabled: Bool
    /// Glass size preference mirrored here because the widget process can't
    /// read `UserDefaults.standard` — see `WaterGlass`.
    public var hydrationGlassML: Int
    /// Local start-of-day when the snapshot was written (stamped by
    /// `SharedStore.write`). nil on snapshots from older builds — treated as
    /// stale, so readers zero the counters rather than show old totals.
    public var day: Date?
    /// The local start of the day `streak` was last counted on, by the app
    /// or by a background wake. Not `day`: a glass of water, or a wake that
    /// could not read the history, writes the snapshot and counts no streak.
    /// `nil` from a build before it, whose `day` stands for it.
    public var streakDay: Date?
    // How much of the counters above the widget process cannot re-measure —
    // the part the app lifted over raw HealthKit before writing them here, and
    // the floor the widget's own live read may not drop below (issue #214).
    //
    // Two overlays feed it, and neither is visible from the widget target: the
    // Connect IQ contribution (#189), which lives in the app's own
    // `UserDefaults.standard` and only ever arrives over BLE, and the
    // post-walk `PendingWalkTracker` target (#158, #203), which lives in `TodayStore`'s
    // memory and covers the minute HealthKit takes to flush a finished walk.
    // Steps and distance take the max of both; minutes only ever see the watch,
    // since the walk overlay deliberately never fakes exercise minutes.
    //
    // Primitive numbers on purpose — the widget must know the three values it
    // may not drop, not either overlay's persistence format. Always ≤ the
    // counters they sit under: a floor above the total it accompanies would let
    // the widget rebuild a day the app itself refuses to show (#201).
    //
    // 0 means "measured, and nothing was lifted" — the ordinary pass of a user
    // with no Garmin watch and no walk in flight. nil means "unknown", and only
    // ever comes from a snapshot written before #214 shipped: `mergingLiveCounters`
    // then falls back to the pre-#214 rule for that one snapshot, so the update
    // itself can't drop a Garmin user's totals in the window before the app or a
    // background wake republishes.
    public var floorSteps: Int?
    public var floorMinutes: Int?
    public var floorDistanceKm: Double?
    /// Which activity the user picked, so the widgets' glyph can follow it the
    /// way the app's own ring does (issue #222).
    ///
    /// A presentation input, never a measurement: nothing downstream of it
    /// counts anything, it only chooses between a walking, a running and a
    /// mixed figure. The widget process has no other way to know — it can't
    /// read `UserDefaults.standard`, only the app group — and this snapshot is
    /// written by the same pass that already publishes the mode to the Watch
    /// (`TodayStore+WidgetPublication`), so it costs one field and no new
    /// channel.
    ///
    /// Defaults to `.walking` when absent, matching `UserPreferences`: a
    /// snapshot written before this shipped belongs to an install that had no
    /// choice to make, and walking is what it was showing.
    public var activityMode: ActivityMode
    /// The day's outing window, in minutes after midnight, for « Départ dans
    /// 25 min » in « Ta journée » (#1216); `nil` without one, or from a build
    /// before it.
    public var walkWindowMinutes: Int?
    /// The end of that window, in minutes after midnight: « C'est l'heure de
    /// bouger » stops there (#1725). `nil` without a window, or from a build
    /// before it, whose window is read as over once it has begun.
    public var walkWindowEndMinutes: Int?
    /// « 8° · Ensoleillé », the weather the home's top card shows (#1216);
    /// `nil` without a forecast.
    public var weatherText: String?
    /// The sky of that forecast, for its symbol beside the text (#1310);
    /// `nil` without one, or from a build before it.
    public var weatherSky: WeatherSky?
    /// The sport « Démarrer » starts, the last one (#743), for « Démarrer ·
    /// Marche » in « Ta journée » (#1230); `nil` from a build before it.
    public var startActivity: SessionActivity?
    /// When the counters above were last read from Santé, by the app or by a
    /// widget's own read: what « Il y a 3 min » counts from. Not the date of
    /// the write: a pass that could not read Santé keeps the counters and
    /// their date. `nil` from a build before it, which shows no age.
    public var writtenAt: Date?
    /// When the app wrote `weatherText`; `nil` without a forecast, or from a
    /// build before it. See `currentWeather(at:)`.
    public var weatherAt: Date?
    /// The days the user moves on, which tell a streak in danger from a rest
    /// day (#758); `nil` from a build before it, whose streak is never said
    /// to be in danger.
    public var activeDays: Set<Weekday>?
    /// The pause under way or about to start (#753), `nil` without one or from
    /// a build before it. The day's goal reached ends it.
    public var pause: StreakPause?

    /// How long « Ta journée » shows a forecast: « 8° · Pluie » written in the
    /// morning says nothing of the afternoon.
    public static let weatherLifetime: TimeInterval = 2 * 3_600

    public static let placeholder = WidgetSnapshot(
        steps: 0, stepsGoal: DailyGoals.Defaults.steps, minutes: 0, minutesGoal: DailyGoals.Defaults.minutes,
        distanceKm: 0, calories: 0, streak: 0
    )

    public init(
        steps: Int,
        stepsGoal: Int,
        minutes: Int,
        minutesGoal: Int,
        distanceKm: Double,
        calories: Int,
        streak: Int,
        waterML: Int = 0,
        waterGoalML: Int = DailyGoals.Defaults.waterML,
        hydrationEnabled: Bool = false,
        hydrationGlassML: Int = DailyGoals.Defaults.glassML,
        day: Date? = nil,
        floorSteps: Int? = nil,
        floorMinutes: Int? = nil,
        floorDistanceKm: Double? = nil,
        activityMode: ActivityMode = .walking,
        streakIsAtLeast: Bool = false,
        walkWindowMinutes: Int? = nil,
        weatherText: String? = nil,
        weatherSky: WeatherSky? = nil,
        startActivity: SessionActivity? = nil,
        writtenAt: Date? = nil,
        weatherAt: Date? = nil,
        streakDay: Date? = nil,
        walkWindowEndMinutes: Int? = nil,
        activeDays: Set<Weekday>? = nil,
        pause: StreakPause? = nil
    ) {
        self.steps = steps
        self.stepsGoal = stepsGoal
        self.minutes = minutes
        self.minutesGoal = minutesGoal
        self.distanceKm = distanceKm
        self.calories = calories
        self.streak = streak
        self.waterML = waterML
        self.waterGoalML = waterGoalML
        self.hydrationEnabled = hydrationEnabled
        self.hydrationGlassML = hydrationGlassML
        self.day = day
        self.floorSteps = floorSteps
        self.floorMinutes = floorMinutes
        self.floorDistanceKm = floorDistanceKm
        self.activityMode = activityMode
        self.streakIsAtLeast = streakIsAtLeast
        self.walkWindowMinutes = walkWindowMinutes
        self.weatherText = weatherText
        self.weatherSky = weatherSky
        self.startActivity = startActivity
        self.writtenAt = writtenAt
        self.weatherAt = weatherAt
        self.streakDay = streakDay
        self.walkWindowEndMinutes = walkWindowEndMinutes
        self.activeDays = activeDays
        self.pause = pause
    }

    /// Whether the day's minutes reach their goal.
    public var isGoalMet: Bool { minutes >= minutesGoal }

    /// The forecast and its sky while they are younger than `weatherLifetime`
    /// at `date`; `nil` past it, and for a forecast with no date.
    public func currentWeather(at date: Date) -> (text: String, sky: WeatherSky?)? {
        guard let weatherText, let weatherAt,
              date.timeIntervalSince(weatherAt) < Self.weatherLifetime else { return nil }
        return (weatherText, weatherSky)
    }

    /// The streak as far as `today` can vouch for it: the snapshot's own when
    /// it was counted today or yesterday, `nil` when a whole day went by
    /// without a count. That day was counted by nobody, so the figure is
    /// neither kept nor zeroed.
    ///
    /// Yesterday is the calendar's day before `today`, not `today` less a
    /// day: where the clocks go forward at midnight the two differ by an
    /// hour, and a streak counted the day before read as unknown (#1723).
    public func knownStreak(on today: Date = Calendar.current.startOfDay(for: .now), calendar: Calendar = .current) -> Int? {
        guard let counted = streakDay ?? day, counted >= calendar.startOfDay(-1, daysFrom: today) else { return nil }
        return streak
    }

    /// This snapshot as it is written on `today`: the counters' day becomes
    /// `today`, and the streak keeps the day it was counted on. A snapshot
    /// from a build before `streakDay` had its streak vouched for by `day`,
    /// which is therefore kept as the streak's before it is replaced.
    public func stamped(for today: Date) -> WidgetSnapshot {
        var stamped = self
        if stamped.streakDay == nil { stamped.streakDay = day }
        stamped.day = today
        return stamped
    }

    /// Where `date` stands against the day's window, `nil` without one: the
    /// home's own rule (`SlotMoment`), so « Ta journée » says what its top
    /// card says.
    public func slotMoment(at date: Date, calendar: Calendar = .current) -> SlotMoment? {
        SlotMoment(
            startMinutes: walkWindowMinutes,
            end: walkWindowEndMinutes.map(TimeOfDay.init(rawMinutes:)),
            now: date,
            calendar: calendar
        )
    }

    /// A copy with the daily counters zeroed when the snapshot was written on
    /// another day (or carries no day stamp). Goals, streak and the hydration
    /// toggle survive midnight — only the "today" totals go stale.
    /// Whether writing `self` over `stored` would change nothing (#783):
    /// the same figures, already written today. A refresh that measured
    /// nothing new then reloads no widget.
    public func isUnchanged(from stored: WidgetSnapshot?, today: Date = Calendar.current.startOfDay(for: .now)) -> Bool {
        guard let stored, stored.day == today else { return false }
        // The dates say when, not what: a pass that read the same figures
        // again changes nothing a widget draws but an age it counts itself.
        var stamped = self
        stamped.day = stored.day
        stamped.writtenAt = stored.writtenAt
        stamped.weatherAt = stored.weatherAt
        // The streak's day changes what is drawn when it turns the widget's
        // dash into the figure, even an equal one.
        if (knownStreak(on: today) == nil) == (stored.knownStreak(on: today) == nil) {
            stamped.streakDay = stored.streakDay
        }
        return stamped == stored
    }

    public func zeroedIfStale(today: Date = Calendar.current.startOfDay(for: .now)) -> WidgetSnapshot {
        guard day != today else { return self }
        var copy = self
        copy.steps = 0
        copy.minutes = 0
        copy.distanceKm = 0
        copy.calories = 0
        copy.waterML = 0
        // The floor is day-scoped like every overlay that feeds it (#144, #152,
        // #203): what the watch measured yesterday, or a walk taken yesterday,
        // may not hold up a counter today. Zero rather than nil — the counters
        // above are now known-zero, so the floor under them is known-zero too,
        // and nil is reserved for "written before #214" (see the fields).
        copy.floorSteps = 0
        copy.floorMinutes = 0
        copy.floorDistanceKm = 0
        // Zeros nobody had to read: known since the day began.
        copy.writtenAt = today
        return copy
    }

    /// This snapshot with a widget process's own live HealthKit reads folded
    /// in. A `nil` leg is a read HealthKit refused (locked phone) and keeps the
    /// stored value, as before.
    ///
    /// **`max` against the travelling floor, not against the stored total.**
    /// Steps, minutes and distance are the three counters the app can have
    /// lifted above raw HealthKit before writing them here — the Connect IQ
    /// overlay (#189) and the post-walk `PendingWalkTracker` target (#158) — and the
    /// widget process can measure neither, since it only ever talks to
    /// HealthKit. Overwriting them with the live read would discard both on
    /// every render: a Garmin-only user would see numbers lower than the app's
    /// from the same second, and a walk that just ended would vanish from the
    /// widget the instant `publishToWidgets` reloaded the timeline. So what
    /// those overlays contributed stays a floor — `floor*`, which carries their
    /// combined lift (see the fields).
    ///
    /// That lift, though — and nothing else. Comparing against `self.steps`,
    /// which is itself `max(healthKit, lift)`, also pinned the *purely
    /// HealthKit* part at the day's high: a walk deleted in Santé, or a
    /// duplicate Garmin Connect corrected downwards, stayed on the widget until
    /// the app republished, and for a user with no watch and no walk in flight
    /// the `max` was pure latency for no invariant at all (issue #214).
    /// Comparing against `floor*` instead keeps both guarantees and lets a
    /// legitimate fall through on the next render — the same rule the
    /// background path has always applied (`HealthBackgroundDelivery`).
    ///
    /// A `nil` floor is not "no floor", it is "not recorded": only a snapshot
    /// written before #214 shipped has one, and for that snapshot the pre-#214
    /// rule applies unchanged (`?? self.steps`). Reading it as zero instead
    /// would collapse a Garmin user's counters to a not-yet-synced HealthKit on
    /// the first render after the update — briefly the exact #189 symptom this
    /// snapshot exists to prevent. Every snapshot this build writes records the
    /// floor, so the fallback lasts until the first refresh or background wake.
    ///
    /// Never a sum: both terms describe the same day, so this is the `max` the
    /// app applies (`GarminSnapshotOverlay`), with the minutes cap of
    /// `ActiveMinutes`.
    ///
    /// Calories and water are plain overwrites: no overlay ever raises them,
    /// and water legitimately goes *down* when a glass is deleted.
    ///
    /// Call on a `zeroedIfStale()` receiver — the `max` must not have
    /// yesterday's floor on the other side.
    ///
    /// `readAt`, the date of this read, becomes the counters' date when the
    /// steps were read: Santé answers every counter or none (a locked phone),
    /// and a read of the water alone leaves the date of the others as it was.
    public func mergingLiveCounters(
        steps: Int?,
        minutes: Int?,
        distanceKm: Double?,
        calories: Int?,
        waterML: Int?,
        readAt: Date? = nil
    ) -> WidgetSnapshot {
        var merged = self
        if steps != nil, let readAt { merged.writtenAt = readAt }
        if let steps { merged.steps = max(steps, floorSteps ?? self.steps) }
        if let minutes { merged.minutes = ActiveMinutes.merged(minutes, with: floorMinutes ?? self.minutes) }
        if let distanceKm { merged.distanceKm = max(distanceKm, floorDistanceKm ?? self.distanceKm) }
        if let calories { merged.calories = calories }
        if let waterML { merged.waterML = waterML }
        return merged
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        steps = try container.decode(Int.self, forKey: .steps)
        stepsGoal = try container.decode(Int.self, forKey: .stepsGoal)
        minutes = try container.decode(Int.self, forKey: .minutes)
        minutesGoal = try container.decode(Int.self, forKey: .minutesGoal)
        distanceKm = try container.decode(Double.self, forKey: .distanceKm)
        calories = try container.decode(Int.self, forKey: .calories)
        streak = try container.decode(Int.self, forKey: .streak)
        streakIsAtLeast = try container.decodeIfPresent(Bool.self, forKey: .streakIsAtLeast) ?? false
        waterML = try container.decodeIfPresent(Int.self, forKey: .waterML) ?? 0
        waterGoalML = try container.decodeIfPresent(Int.self, forKey: .waterGoalML) ?? DailyGoals.Defaults.waterML
        hydrationEnabled = try container.decodeIfPresent(Bool.self, forKey: .hydrationEnabled) ?? false
        hydrationGlassML = try container.decodeIfPresent(Int.self, forKey: .hydrationGlassML) ?? DailyGoals.Defaults.glassML
        day = try container.decodeIfPresent(Date.self, forKey: .day)
        // Absent on pre-#214 payloads only, and deliberately left nil there
        // rather than defaulted to 0 — see `mergingLiveCounters`.
        floorSteps = try container.decodeIfPresent(Int.self, forKey: .floorSteps)
        floorMinutes = try container.decodeIfPresent(Int.self, forKey: .floorMinutes)
        floorDistanceKm = try container.decodeIfPresent(Double.self, forKey: .floorDistanceKm)
        // Decoded through the raw string rather than as `ActivityMode` so an
        // unknown case can never take the whole snapshot down with it. A build
        // that adds a fourth mode would otherwise blank every widget of anyone
        // who downgrades — for a field that only picks a glyph. Absent, or a
        // case this build doesn't know, both mean "show the default figure".
        let rawActivityMode = try container.decodeIfPresent(String.self, forKey: .activityMode)
        activityMode = rawActivityMode.flatMap(ActivityMode.init(rawValue:)) ?? .walking
        walkWindowMinutes = try container.decodeIfPresent(Int.self, forKey: .walkWindowMinutes)
        walkWindowEndMinutes = try? container.decodeIfPresent(Int.self, forKey: .walkWindowEndMinutes)
        weatherText = try container.decodeIfPresent(String.self, forKey: .weatherText)
        // Through the raw string too: a sky this build does not know drops
        // the symbol, never the widget.
        weatherSky = (try? container.decodeIfPresent(String.self, forKey: .weatherSky)).flatMap { $0 }
            .flatMap(WeatherSky.init(rawValue:))
        // Through the raw string, like the mode: a sport this build does not
        // know leaves the button generic rather than the widget blank.
        startActivity = (try? container.decodeIfPresent(String.self, forKey: .startActivity)).flatMap { $0 }
            .flatMap(SessionActivity.init(rawValue:))
        // A date this build cannot read is no date, never no snapshot.
        writtenAt = try? container.decodeIfPresent(Date.self, forKey: .writtenAt)
        weatherAt = try? container.decodeIfPresent(Date.self, forKey: .weatherAt)
        streakDay = try? container.decodeIfPresent(Date.self, forKey: .streakDay)
        activeDays = try? container.decodeIfPresent(Set<Weekday>.self, forKey: .activeDays)
        pause = try? container.decodeIfPresent(StreakPause.self, forKey: .pause)
    }
}

/// Read/write the widget snapshot in the shared app-group container.
nonisolated public enum SharedStore {
    public static let suiteName = "group.com.eno33.foulee"

    #if DEBUG
    /// The suite reads and writes actually go to. Production is `suiteName`,
    /// and the only thing that ever moves it is the screenshot capture mode
    /// (`ScreenshotMode.activateIfRequested`), which points it at a throwaway
    /// domain before any store exists to read it.
    ///
    /// The seam lives here rather than at the call sites because two of them
    /// reach the app group on a capture run — the Aujourd'hui refresh and the
    /// hydration refresh — and a fabricated snapshot must not land in the real
    /// group under any of them. It would land there stamped with the *real*
    /// day, too: `write` reads the wall clock, not the injected `date`
    /// dependency, so the widgets would take seeded numbers for today's
    /// genuine ones.
    ///
    /// `nonisolated(unsafe)`: assigned once, from `FouleeApp.init()`, before
    /// anything has read it. Debug-only, so a Release build has no way to point
    /// this anywhere but the app group.
    nonisolated(unsafe) public static var activeSuiteName = suiteName
    #else
    public static let activeSuiteName = suiteName
    #endif

    private static let key = "widget.snapshot"
    private static var defaults: UserDefaults? { UserDefaults(suiteName: activeSuiteName) }

    public static func write(_ snapshot: WidgetSnapshot) {
        // Stamp the write day so readers can tell today's totals from
        // yesterday's leftovers after midnight. The streak keeps its own.
        defaults?.setEncoded(snapshot.stamped(for: Calendar.current.startOfDay(for: .now)), forKey: key)
    }

    public static func read() -> WidgetSnapshot? {
        defaults?.decoded(WidgetSnapshot.self, forKey: key)
    }

    /// Update only today's water intake, preserving the rest of the snapshot —
    /// the hydration flow (app card or notification action) knows the new
    /// intake but not the walk metrics.
    public static func updateWater(intakeML: Int) {
        // Zero stale counters first: the first drink of a new day must not
        // resurrect yesterday's steps under today's stamp.
        var snapshot = (read() ?? .placeholder).zeroedIfStale()
        snapshot.waterML = intakeML
        write(snapshot)
    }
}

nonisolated public extension WidgetSnapshot {
    /// Whether a counter or a goal the widgets draw differs between two
    /// states of the app group; the dates, the water and the rest do not count.
    static func countersMoved(from before: WidgetSnapshot?, to after: WidgetSnapshot?) -> Bool {
        func counters(_ snapshot: WidgetSnapshot?) -> [Double]? {
            snapshot.map {
                [Double($0.steps), Double($0.stepsGoal), Double($0.minutes), Double($0.minutesGoal), $0.distanceKm, Double($0.calories)]
            }
        }
        return counters(before) != counters(after)
    }
}
