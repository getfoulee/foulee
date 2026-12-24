import FouleeDomain
import Foundation

/// What the home's cards show of the week and the sessions (#1583). The
/// store's pass reads it (`RecapStore.refreshHome`); the cards only draw it,
/// so none of them depends on another being on screen.
extension TodayStore {
    /// The week in progress, `nil` until a pass has read it.
    var week: Recap? { recap.recaps[.week] }

    /// The latest outing, for « Dernière sortie ».
    var lastOuting: WorkoutSummary? { recap.lastOuting }

    /// The month's sessions so far, which tell « Sortie terminée » from
    /// « Objectif atteint » (#1305).
    var monthWorkouts: [WorkoutSummary] { recap.monthWorkouts }
}
