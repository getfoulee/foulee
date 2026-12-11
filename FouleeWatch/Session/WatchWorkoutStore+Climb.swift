import FouleeDomain
import FouleeHealth
import Foundation

/// Each leg's share of the outing's climb and descent (issues #535, #564).
extension WatchWorkoutStore {
    /// Stamp the leg closing at `end` with the climb and descent since
    /// `start`, before it is saved. **Never a reason to lose the leg**: a
    /// stamp HealthKit refuses costs the climb, logged, and the save goes on.
    func stampClimb(on handle: WorkoutSessionHandle, from start: Date, to end: Date) async {
        await stampRuns(on: handle)
        let elevation = climb.trail.elevation(from: start, to: end)
        // Under a metre is the barometer's noise, and no climb is no stamp:
        // the phone reads a missing one as « not measured ».
        guard elevation.ascent >= 1 || elevation.descent >= 1 else { return }
        do {
            // Bounded (#972): `stop()` awaits this stamp before saving.
            try await bounded(Self.sideDeadline) { try await handle.addMetadata(elevation.metadata) }
        } catch {
            FouleeLog.session.error("dénivelé non enregistré : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The sets or interval steps sent to the iPhone (#995), kept on the
    /// workout too: the iPhone reads them from Santé when the transfer never
    /// arrived. Like the climb, never a reason to lose the leg.
    func stamp(_ detail: SessionDetail?, on handle: WorkoutSessionHandle) async {
        guard let detail else { return }
        do {
            try await bounded(Self.sideDeadline) { try await handle.addMetadata(detail.workoutMetadata) }
        } catch {
            FouleeLog.session.error("détail de séance non inscrit dans Santé : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The runs down the slope counted on skis or a board (#904), which the
    /// iPhone's detail shows: Santé has no figure for them. A sport on snow
    /// is one leg from start to finish, so the outing's count is the leg's.
    private func stampRuns(on handle: WorkoutSessionHandle) async {
        guard currentActivity.sport.descriptor.capabilities.contains(.runs), climb.runs.runs > 0 else { return }
        do {
            try await handle.addMetadata([FouleeWorkoutMetadata.runs: climb.runs.runs])
        } catch {
            FouleeLog.session.error("descentes non enregistrées : \(error.localizedDescription, privacy: .public)")
        }
    }
}
