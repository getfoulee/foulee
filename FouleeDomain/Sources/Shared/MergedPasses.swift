import Foundation

/// Work asked for from several places at once, done one pass at a time
/// (#1585).
///
/// A Garmin sync wakes three Santé observers within the same second, and each
/// one used to read the day on its own. Here the first wake starts a pass;
/// those that arrive while it runs are merged, and one more pass serves them
/// all once it is over. A caller returns when a pass that started after its
/// wake has ended, so an observer hands Santé its completion handler back
/// only once its sample was read.
///
/// A pass is given up on once `deadline` returns (`Deadline`): its task is
/// cancelled, its callers return, and the next wake starts a new pass. A call
/// to the system that cancellation cannot reach finishes unobserved; the pass
/// checks `Task.isCancelled` before it writes anything.
public actor MergedPasses<Kinds: SetAlgebra & Sendable> {
    private let pass: @Sendable (Kinds) async -> Void
    private let deadline: @Sendable () async -> Void
    private var pending = Kinds()
    private var waiters: [UUID: CheckedContinuation<Void, Never>] = [:]
    private var isDraining = false

    /// `deadline` is a wait, called once per pass: see `Deadline.run`.
    public init(
        expiringAfter deadline: @escaping @Sendable () async -> Void,
        pass: @escaping @Sendable (Kinds) async -> Void
    ) {
        self.deadline = deadline
        self.pass = pass
    }

    /// How many callers wait for a pass to end.
    var waiting: Int { waiters.count }

    /// Ask for a pass over `kinds`, and wait for it. A caller whose task is
    /// cancelled returns at once; the pass goes on for the others.
    public func wake(kinds: Kinds) async {
        pending.formUnion(kinds)
        let id = UUID()
        if !isDraining {
            isDraining = true
            Task { await self.drain() }
        }
        await withTaskCancellationHandler {
            await withCheckedContinuation { waiters[id] = $0 }
        } onCancel: {
            Task { await self.release(id) }
        }
    }

    private func release(_ id: UUID) {
        waiters.removeValue(forKey: id)?.resume()
    }

    private func drain() async {
        while !waiters.isEmpty {
            let kinds = pending
            pending = Kinds()
            let served = Array(waiters.keys)
            await run(kinds)
            for id in served { release(id) }
        }
        isDraining = false
    }

    private func run(_ kinds: Kinds) async {
        let pass = pass
        let work = Task { await pass(kinds) }
        _ = try? await Deadline.run({ await work.value }, expiringAfter: deadline)
        work.cancel()
    }
}
