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
        await addMetadata(on: handle, lost: "dénivelé") { elevation.metadata }
    }

    /// The sets or interval steps sent to the iPhone (#995), kept on the
    /// workout too: the iPhone reads them from Santé when the transfer never
    /// arrived. Like the climb, never a reason to lose the leg.
    func stamp(_ detail: SessionDetail?, on handle: WorkoutSessionHandle) async {
        guard let detail else { return }
        await addMetadata(on: handle, lost: "détail de séance") { detail.workoutMetadata }
    }

    /// The runs down the slope counted on skis or a board (#904), which the
    /// iPhone's detail shows: Santé has no figure for them. A sport on snow
    /// is one leg from start to finish, so the outing's count is the leg's.
    private func stampRuns(on handle: WorkoutSessionHandle) async {
        let runs = climb.runs.runs
        guard currentActivity.sport.descriptor.capabilities.contains(.runs), runs > 0 else { return }
        await addMetadata(on: handle, lost: "descentes") { [FouleeWorkoutMetadata.runs: runs] }
    }

    /// Writes what `metadata` gives on the leg about to be saved. Bounded
    /// (#972, #1006): `stop()` awaits every one of these before saving, and a
    /// write HealthKit never answers held « Enregistrement… » for good. A
    /// write refused or given up on costs what it carried, logged as `lost`.
    private func addMetadata(
        on handle: WorkoutSessionHandle,
        lost: String,
        _ metadata: @escaping @Sendable () -> [String: Any]
    ) async {
        do {
            try await bounded(Self.sideDeadline) { try await handle.addMetadata(metadata()) }
        } catch {
            FouleeLog.session.error(
                "\(lost, privacy: .public) non inscrit dans Santé : \(error.localizedDescription, privacy: .public)"
            )
        }
    }
}
