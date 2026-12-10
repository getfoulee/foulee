import Foundation
import os

/// A call to the system given up on once a deadline passes (issue #972).
///
/// HealthKit and the mirrored session answer through continuations that
/// cancellation cannot reach: one that never resumes holds its caller for
/// ever. The watch's save hung that way behind « Enregistrement… » for more
/// than an hour, every control disabled.
///
/// So the call and the deadline race, and the first to finish settles the
/// result. Not a task group, which would wait for the abandoned call before
/// returning: here the call that lost keeps running unobserved, and whatever
/// it does later lands nowhere.
nonisolated public enum Deadline {
    /// What a call that ran out of time throws.
    public struct Expired: LocalizedError, Equatable, Sendable {
        public init() {}

        public var errorDescription: String? {
            kitText("Pas de réponse à temps.")
        }
    }

    /// `operation`'s result, or `Expired` if `deadline` returns first.
    ///
    /// `deadline` is a wait rather than a duration so a test drives it without
    /// a clock: a wait that returns at once expires, one that never returns
    /// cannot.
    public static func run<T: Sendable>(
        _ operation: @escaping @Sendable () async throws -> T,
        expiringAfter deadline: @escaping @Sendable () async -> Void
    ) async throws -> T {
        let settled = OSAllocatedUnfairLock(initialState: false)
        return try await withCheckedThrowingContinuation { continuation in
            @Sendable func settle(_ result: Result<T, any Error>) {
                let isFirst = settled.withLock { done -> Bool in
                    guard !done else { return false }
                    done = true
                    return true
                }
                guard isFirst else { return }
                continuation.resume(with: result)
            }
            let timer = Task {
                await deadline()
                settle(.failure(Expired()))
            }
            Task {
                do {
                    settle(.success(try await operation()))
                } catch {
                    settle(.failure(error))
                }
                timer.cancel()
            }
        }
    }

    /// A deadline `duration` from now, on the real clock: for the apps, never
    /// for a test.
    public static func after(_ duration: Duration) -> @Sendable () async -> Void {
        { try? await Task.sleep(for: duration) }
    }
}
