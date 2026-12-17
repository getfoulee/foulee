import FouleeDomain
import Foundation

extension WatchWorkoutStore {
    /// The water lock on for a swim (#751): the screen ignores the water, and
    /// the crown unlocks it at the end.
    func lockWaterIfSwimming(_ activity: SessionActivity) {
        guard activity.sport.descriptor.family == .swimming else { return }
        lockScreen()
    }

    /// « Verrouiller » in Contrôles (#1326): the same lock, on demand. Rain,
    /// sweat or a sleeve otherwise tap the screen for the wearer; the crown
    /// unlocks it, as after a swim.
    func lockScreen() {
        lockWater()
    }
}
