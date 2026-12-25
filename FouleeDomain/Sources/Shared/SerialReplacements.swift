import Foundation

/// Sets of pending requests replaced one at a time, and only when what they
/// are made from changed (#1585).
///
/// The reminders are replaced whole: every request removed, then every one
/// added again. Two replacements of the same set that overlap leave a mix of
/// both, and one made from the same inputs as the last adds fifteen requests
/// to change nothing. Every replacement goes through here: they run in the
/// order they were asked, each reads its inputs once the one before it is
/// over, and a set whose inputs are those it was last replaced with is left
/// alone.
///
/// What was applied is kept in memory only: the first replacement after a
/// launch always runs.
public actor SerialReplacements<Key: Hashable & Sendable, Inputs: Equatable & Sendable> {
    private var applied: [Key: Inputs] = [:]
    private var tail: Task<Void, Never>?

    public init() {}

    /// Replace `key`'s requests with those of `inputs`, unless they are the
    /// inputs it was last replaced with. `false` when the replacement failed:
    /// the set is then replaced again the next time, whatever its inputs.
    @discardableResult
    public func replace(
        _ key: Key,
        from inputs: @escaping @Sendable () async -> Inputs,
        with operation: @escaping @Sendable (Inputs) async throws -> Void
    ) async -> Bool {
        await inTurn {
            let inputs = await inputs()
            guard await self.applied(to: key) != inputs else { return true }
            await self.forget(key)
            guard (try? await operation(inputs)) != nil else { return false }
            await self.keep(inputs, for: key)
            return true
        }
    }

    /// Change part of `key`'s requests, in turn like a replacement. The set
    /// no longer matches the inputs it was replaced with: the next
    /// replacement runs. `false` when the change failed.
    @discardableResult
    public func change(_ key: Key, with operation: @escaping @Sendable () async throws -> Void) async -> Bool {
        await inTurn {
            await self.forget(key)
            return (try? await operation()) != nil
        }
    }

    private func inTurn(_ operation: @escaping @Sendable () async -> Bool) async -> Bool {
        let previous = tail
        let task = Task {
            await previous?.value
            return await operation()
        }
        tail = Task { _ = await task.value }
        return await task.value
    }

    private func applied(to key: Key) -> Inputs? { applied[key] }

    private func forget(_ key: Key) { applied[key] = nil }

    private func keep(_ inputs: Inputs, for key: Key) { applied[key] = inputs }
}
