import Foundation

extension TodayStore {
    /// Refresh the dashboard whenever HealthKit reports new data, so passive
    /// steps/distance/calories show up live without reopening the app.
    ///
    /// A burst of changes (steps, distance and calories written together) is
    /// one refresh (#783); the loop ends with the screen.
    func startObservingHealthChanges(_ observe: () -> AsyncStream<Void>) {
        guard observerTask == nil else { return }
        let changes = observe()
        observerTask = Task { [weak self, continuousClock] in
            for await _ in changes {
                try? await continuousClock.sleep(for: .seconds(1))
                guard let self else { return }
                await refresh()
            }
        }
    }
}
