import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The background wake reads the preferences the app wrote (issue #194).
@Suite struct BackgroundStreakPreferencesTests {
    private func cleanDefaults() -> UserDefaults {
        UserDefaults(suiteName: "test.streak.\(UUID().uuidString)")!
    }

    /// Through the writer rather than the raw keys: pinning literals here
    /// would let a rename in `UserPreferences.Keys` pass while the background
    /// path silently fell back to 20 / workWeek for every user with custom
    /// settings — the app-vs-widget divergence this design exists to prevent.
    @Test func preferencesReadWhatUserPreferencesWrote() {
        let defaults = cleanDefaults()
        let prefs = UserPreferences(defaults: defaults)
        prefs.minutesGoal = 45
        prefs.activeDays = [.saturday, .sunday]
        // Read here only to be pushed to the Watch, never to feed the streak
        // (issue #223): a background wake that fell back to `.walking` would
        // reset a runner's watch to stamping walks.
        prefs.activityMode = .running
        let preferences = BackgroundStreakRefresh.preferences(defaults: defaults)
        #expect(preferences.goalMinutes == 45)
        #expect(preferences.activeDays == [.saturday, .sunday])
        #expect(preferences.activityMode == .running)
    }
}
