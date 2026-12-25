import Dependencies
import SwiftUI

extension View {
    /// Runs `action` when the view appears, then each time `value` changed
    /// and has stayed the same for `delay`: the steps of a slider end in one
    /// run, not one each.
    func task<Value: Equatable>(
        settled value: Value,
        for delay: Duration = .milliseconds(400),
        _ action: @escaping @MainActor () async -> Void
    ) -> some View {
        modifier(SettledTask(value: value, delay: delay, action: action))
    }
}

private struct SettledTask<Value: Equatable>: ViewModifier {
    let value: Value
    let delay: Duration
    let action: @MainActor () async -> Void
    @State private var hasRun = false
    @Dependency(\.continuousClock) private var clock

    func body(content: Content) -> some View {
        content.task(id: value) {
            if hasRun {
                try? await clock.sleep(for: delay)
                guard !Task.isCancelled else { return }
            }
            hasRun = true
            await action()
        }
    }
}
