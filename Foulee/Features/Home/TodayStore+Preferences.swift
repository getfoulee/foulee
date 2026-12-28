import FouleeDomain
import Foundation

/// What the home reads of the user's preferences, as one value: the `id` of
/// the task that applies them, and what a change is detected against.
nonisolated struct TodayInputs: Equatable, Sendable {
    var stepsGoal: Int
    var minutesGoal: Int
    /// The time slot's start, `nil` without a slot (#931).
    var slotStart: TimeOfDay?
    /// Its end: the home counts down to it once the slot has begun.
    var slotEnd: TimeOfDay?
    var activeDays: Set<Weekday>
    /// The pauses of the streak, and the day the home's question about one
    /// was last answered for (#753).
    var pauses: [StreakPause]
    var gapAnswered: CalendarDay?
    /// The hydration settings and the sports feed no figure of the home: the
    /// watch needs them, to show the same card and to start its own sessions
    /// (issues #223, #743).
    var hydrationEnabled: Bool
    var hydrationGoalML: Int
    var hydrationGlassML: Int
    var hydrationSnoozeMinutes: Int
    var favoriteSports: Set<SportID>
    var lastSport: LastSport?

    init(_ preferences: PreferencesSnapshot, lastSport: LastSport?) {
        stepsGoal = preferences.stepsGoal
        minutesGoal = preferences.minutesGoal
        slotStart = preferences.timeSlot?.lowerBound
        slotEnd = preferences.timeSlot?.upperBound
        activeDays = preferences.activeDays
        pauses = preferences.streakPauses
        gapAnswered = preferences.streakGapAnswered
        hydrationEnabled = preferences.hydrationEnabled
        hydrationGoalML = preferences.hydrationGoalML
        hydrationGlassML = preferences.hydrationGlassML
        hydrationSnoozeMinutes = preferences.hydrationSnoozeMinutes
        favoriteSports = preferences.favoriteSports
        self.lastSport = lastSport
    }

    /// What the store holds until the screen applies the user's: the
    /// defaults, with a slot at noon and no hydration.
    static let beforeFirstApply: TodayInputs = {
        var inputs = TodayInputs(PreferencesSnapshot(), lastSport: nil)
        inputs.slotStart = TimeOfDay(hour: 12, minute: 0)
        inputs.slotEnd = nil
        inputs.hydrationEnabled = false
        return inputs
    }()
}

extension UserPreferences {
    var todayInputs: TodayInputs { TodayInputs(snapshot, lastSport: lastSport) }
}

/// What the store derives from the user's preferences, and the gate that
/// decides whether a change is worth re-deriving and publishing.
extension TodayStore {
    var stepsGoal: Int { inputs.stepsGoal }
    var minutesGoal: Int { inputs.minutesGoal }
    var activeDays: Set<Weekday> { inputs.activeDays }
    /// The pauses as the history read leaves them, `nil` until one was: see
    /// `settlesPauses(of:in:)`.
    var settledPauses: [StreakPause]? {
        guard isHistoryKnown, let snapshot, !snapshot.isLastKnown else { return nil }
        return snapshot.pauses
    }
    var lastSport: LastSport? { inputs.lastSport }

    /// The time slot's start as the snapshot and the forecast take it: hour
    /// and minute only, `nil` without a slot (#931).
    var walkWindowStart: DateComponents? {
        inputs.slotStart.map { DateComponents(hour: $0.hour, minute: $0.minute) }
    }

    var walkWindowEnd: TimeOfDay? { inputs.slotEnd }

    /// The favourites as the walk / run / both mode the widgets and the Watch
    /// payload still speak in.
    var activityMode: ActivityMode { ActivityMode(favorites: inputs.favoriteSports) }

    /// The last sport, or the first favourite, and the sections of
    /// « Quel sport ? » (#743). On the store rather than in `TodayScreen`, so
    /// a test can reach it.
    var sportChoice: SportChoice.Resolved {
        // The iPhone's sports only: an indoor ride is the watch's (#750).
        SportChoice.resolve(last: inputs.lastSport, favorites: inputs.favoriteSports, on: .phone)
    }

    /// The sport the home's buttons name and start: the last one or the first
    /// favourite. A sport picked in « Quel sport ? » becomes it (#1120).
    var startActivity: SessionActivity { sportChoice.activity }

    /// What « Commencer une sortie » starts (#604): the sport the shortcut
    /// names, or exactly what the home button would.
    func startActivity(requested activity: SessionActivity?) -> SessionActivity {
        activity ?? startActivity
    }

    /// The one place an outing starts from the home, on the iPhone or on the
    /// watch (#832): resolves the sport and records it once as the last sport.
    func beginStart(requested activity: SessionActivity?, preferences: UserPreferences) -> SessionActivity {
        let started = startActivity(requested: activity)
        select(started, preferences: preferences)
        return started
    }

    /// Makes `activity` the sport the home's buttons name and start, without
    /// starting it (#1120): « Quel sport ? » only chooses, the user then starts
    /// on the iPhone or the watch when ready. Recorded as the last sport at
    /// once, so the watch's « Démarrer » names it too: the payload carries it
    /// to the wrist, as a sport started there comes back here (#830).
    func select(_ activity: SessionActivity, preferences: UserPreferences) {
        preferences.recordStart(of: activity)
        apply(preferences: preferences)
        publishToWatch()
    }

    /// Whether anything the store holds differs from `preferences`.
    ///
    /// Gates both halves of `apply`: the snapshot re-derivation (goal, days and
    /// window are what the ring and the streak are computed against) *and* the
    /// publish, which is the only thing that carries the hydration prefs and
    /// the activity mode to the Watch. Neither of the latter two is a snapshot
    /// input — they're compared here so a settings change reaches the wrist
    /// without waiting for the next refresh (issue #223).
    ///
    /// The last sport is not compared (#743): it moves at every start, the
    /// streak and the widgets do not depend on it, and the refresh that
    /// follows the outing carries it to the wrist.
    ///
    /// Internal, not private, and that is the point: for a preference the
    /// snapshot doesn't feed, `apply`'s only visible effect is a publish, and
    /// the publish goes through the process-global app group — unassertable
    /// from a suite that runs in parallel. This gate is where such a change is
    /// either noticed or lost, so it is the seam the tests hold.
    func hasChanged(preferences: UserPreferences) -> Bool {
        var held = inputs
        held.lastSport = preferences.lastSport
        return held != preferences.todayInputs
    }
}
