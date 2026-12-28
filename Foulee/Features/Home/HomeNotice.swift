import FouleeDomain
import SwiftUI

/// What the home has to say above the day's goal, if anything.
///
/// One card at most. A failed fetch outranks the Garmin hint —
/// a day can perfectly well hold data *and* a failed fetch, and
/// only the banner explains why the numbers may be wrong.
///
/// No « Pas encore de données » card any more: it showed every
/// morning before the first step, said nothing the zeros below
/// did not, and its « Ouvrir Santé » led nowhere useful —
/// HealthKit never tells an app its read access was refused, so
/// the card could not tell that case from an ordinary empty day.
///
/// The question about a pause (#753) comes last: a day Santé or Garmin has not
/// delivered yet may only look missed.
struct HomeNotice: View {
    let store: TodayStore
    let preferences: UserPreferences

    var body: some View {
        if store.lastError != nil {
            DegradedBanner(state: .healthUnreadable)
        } else if store.showsGarminSyncHint {
            // An unsynced Garmin Connect is a gap with a real fix, so
            // this hint stays.
            GarminSyncHintCard()
        } else if let gap = store.snapshot?.gap {
            StreakGapCard(gap: gap, preferences: preferences)
        }
    }
}
