import FouleeDomain
import Foundation

/// The mirrored copy of the user's preferences: what the store derives from it,
/// and the gate that decides whether a change is worth re-deriving and
/// publishing. Split out of `TodayStore.swift` for the same reason
/// `TodayStore+WidgetPublication.swift` is — that file is at the length limit.
extension TodayStore {
    /// The favourites as the walk / run / both mode the widgets and the Watch
    /// payload still speak in.
    var activityMode: ActivityMode { ActivityMode(favorites: favoriteSports) }

    /// The last sport, or the first favourite, and the sections of
    /// « Quel sport ? » (#743). On the store rather than in `TodayScreen`, so
    /// a test can reach it.
    var sportChoice: SportChoice.Resolved {
        // The iPhone's sports only: an indoor ride is the watch's (#750).
        SportChoice.resolve(last: lastSport, favorites: favoriteSports, on: .phone)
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

    /// The time slot's start as the mirrored copy stores it — hour and minute
    /// only, `nil` without a slot (#931). Not private: `apply` (in
    /// `TodayStore.swift`) stores what it returns and `hasChanged` compares
    /// against it, and they must agree.
    static func window(for preferences: UserPreferences) -> DateComponents? {
        preferences.timeSlot.map { DateComponents(hour: $0.lowerBound.hour, minute: $0.lowerBound.minute) }
    }

    /// Whether anything the mirrored copy holds differs from `preferences`.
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
        preferences.stepsGoal != stepsGoal
            || preferences.minutesGoal != minutesGoal
            || Self.window(for: preferences) != walkWindowStart
            || preferences.activeDays != activeDays
            || preferences.hydrationEnabled != hydrationEnabled
            || preferences.hydrationGoalML != hydrationGoalML
            || preferences.hydrationGlassML != hydrationGlassML
            || preferences.hydrationSnoozeMinutes != hydrationSnoozeMinutes
            || preferences.favoriteSports != favoriteSports
    }
}

/// Single value that flips whenever any preference the Today store reads
/// changes — drives the `.task(id:)` re-sync. File-scope so it stays out of
/// the view's body-length budget.
///
/// Internal rather than private, for the same reason `TodayStore.hasChanged`
/// is: `.task(id:)` lives in a `View` and cannot be driven from a test
/// process, so this key is the only assertable answer to "will a settings
/// change be noticed in the session it was made?".
func todayPreferencesKey(_ preferences: UserPreferences) -> String {
    let goals = "\(preferences.stepsGoal)-\(preferences.minutesGoal)"
    let slot = preferences.timeSlot.map { String($0.lowerBound.rawMinutes) } ?? "none"
    let window = "\(slot)-\(preferences.activeDays.bitmask)"
    let hydration = "\(preferences.hydrationEnabled)-\(preferences.hydrationGoalML)-\(preferences.hydrationGlassML)"
        + "-\(preferences.hydrationSnoozeMinutes)"
    // The favourites and the last sport decide what « Démarrer » starts and
    // what the wrist is sent (issues #224, #743).
    let favorites = preferences.favoriteSports.map(\.rawValue).sorted().joined(separator: ",")
    let sport = "\(favorites)-\(preferences.lastSport?.sport.rawValue ?? "")"
    return "\(goals)-\(window)-\(hydration)-\(sport)"
}
