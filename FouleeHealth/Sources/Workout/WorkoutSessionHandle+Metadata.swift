import FouleeDomain
import Foundation

nonisolated public extension WorkoutSessionHandle {
    /// Writes what `metadata` gives on the workout, when it is **never a
    /// reason to lose it** (#1072): the sport, the leg, the climb, the sets.
    /// A write HealthKit refuses costs what it carried, logged as `what`, and
    /// the session goes on.
    ///
    /// - Parameter deadline: when to give up on a write HealthKit never
    ///   answers (#972, #1006), for a caller that awaits it before saving;
    ///   `nil` waits for the answer.
    @MainActor func addMetadataBestEffort(
        what: String,
        expiringAfter deadline: (@Sendable () async -> Void)? = nil,
        _ metadata: @escaping @Sendable () -> [String: Any]
    ) async {
        let write = addMetadata
        do {
            if let deadline {
                try await Deadline.run({ try await write(metadata()) }, expiringAfter: deadline)
            } else {
                try await write(metadata())
            }
        } catch {
            FouleeLog.session.error(
                "\(what, privacy: .public) non inscrit dans Santé : \(error.localizedDescription, privacy: .public)"
            )
        }
    }
}
