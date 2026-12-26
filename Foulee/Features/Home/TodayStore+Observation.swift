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
                await somethingChanged()
            }
        }
    }

    /// Santé received something, or the day changed at midnight: the home
    /// reads again, or once it is seen again while paused.
    func somethingChanged() async {
        if isObservationPaused {
            missedHealthChange = true
        } else {
            await refresh()
        }
    }

    /// Pauses the Santé observer while nobody looks at the home (#1479,
    /// #1583): a sheet or a full screen covers it, or the app is not in
    /// front. Back, the home reads once, only if something changed meanwhile.
    func setObservationPaused(_ paused: Bool) async {
        isObservationPaused = paused
        guard !paused, missedHealthChange else { return }
        await refresh()
    }

    /// The app left the screen. What Santé receives meanwhile can reach
    /// further back than the days a pass reads again (a watch that syncs,
    /// Garmin Connect), so the pass that follows reads the whole history.
    func didEnterBackground() {
        needsWholeHistory = true
    }
}
