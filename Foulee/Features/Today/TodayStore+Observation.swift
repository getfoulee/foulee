import Foundation

extension TodayStore {
    /// Refresh the dashboard whenever HealthKit reports new data, so passive
    /// steps/distance/calories show up live without reopening the app.
    ///
    /// A burst of changes (steps, distance and calories written together) is
    /// one refresh (#783); the loop ends with the screen. While paused, a
    /// change is only noted (#1479).
    func startObservingHealthChanges(_ observe: () -> AsyncStream<Void>) {
        guard observerTask == nil else { return }
        let changes = observe()
        observerTask = Task { [weak self, continuousClock] in
            for await _ in changes {
                try? await continuousClock.sleep(for: .seconds(1))
                guard let self else { return }
                if isObservationPaused {
                    missedHealthChange = true
                } else {
                    await refresh()
                }
            }
        }
    }

    /// Pauses the Santé observer while nobody looks at the home (#1479): an
    /// outing on the phone covers it, and every batch of steps it writes
    /// would read a year of history again. Back, the home reads once, only
    /// if something changed meanwhile.
    func setObservationPaused(_ paused: Bool) async {
        isObservationPaused = paused
        guard !paused, missedHealthChange else { return }
        await refresh()
    }
}
