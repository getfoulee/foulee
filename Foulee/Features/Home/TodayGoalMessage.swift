import FouleeDomain
import SwiftUI

/// What the goal card says above its two tracks (#1413), in the states the
/// home always had: minutes left, a rest day, the goal reached with or
/// without a session recorded (#1305).
nonisolated enum TodayGoalMessage: Equatable {
    /// « Encore 12 min », « pour atteindre ton objectif ». Never below zero.
    case minutesLeft(Int)
    /// « Jour de repos », and whether the day moved anyway (#1083).
    case restDay(moved: Bool)
    /// « En pause » (#753).
    case paused
    /// The goal reached, as `completion` says it, with today's minutes.
    case reached(DayCompletion, minutes: Int)

    init(_ snapshot: TodaySnapshot, completion: DayCompletion) {
        if snapshot.hasWalkedToday {
            self = .reached(completion, minutes: snapshot.minutes)
        } else if snapshot.isPaused {
            self = .paused
        } else if snapshot.isRestDay {
            self = .restDay(moved: snapshot.movedOnRestDay)
        } else {
            self = .minutesLeft(max(snapshot.minutesGoal - snapshot.minutes, 0))
        }
    }
}

extension GoalTrack {
    /// The minutes' track of the home: full once the day counts, even when
    /// the logged minutes round just under the goal, as the ring was.
    static func todayMinutes(_ snapshot: TodaySnapshot) -> GoalTrack {
        var track = GoalTrack.minutes(snapshot.minutes, goal: snapshot.minutesGoal)
        if snapshot.hasWalkedToday { track.fill = 1 }
        return track
    }

    /// The steps' track of the home.
    static func todaySteps(_ snapshot: TodaySnapshot) -> GoalTrack {
        .steps(snapshot.steps, goal: snapshot.stepsGoal)
    }
}
