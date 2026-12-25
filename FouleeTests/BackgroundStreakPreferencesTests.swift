import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The background wake reads the preferences the app wrote (issue #194).
@Suite struct BackgroundStreakPreferencesTests {
    private func cleanDefaults() -> UserDefaults {
        UserDefaults(suiteName: "test.streak.\(UUID().uuidString)")!
    }

    /// Through the writer rather than the raw keys: the wake and the screens
    /// must read one set of settings, or the background path falls back to
    /// 20 / workWeek for every user with custom settings, the app-vs-widget
    /// divergence this design exists to prevent.
    @Test func preferencesReadWhatUserPreferencesWrote() {
        let defaults = cleanDefaults()
        let prefs = UserPreferences(defaults: defaults)
        prefs.minutesGoal = 45
        prefs.activeDays = [.saturday, .sunday]
        // Read here only to be pushed to the Watch, never to feed the streak
        // (issue #223): a background wake that fell back to `.walking` would
        // reset a runner's watch to stamping walks.
        prefs.activityMode = .running
        let preferences = PreferencesSnapshot(defaults: defaults)
        #expect(preferences.minutesGoal == 45)
        #expect(preferences.activeDays == [.saturday, .sunday])
        #expect(preferences.activityMode == .running)
        #expect(preferences == prefs.snapshot)
    }

    @Test func aWakeBeforeAnyLaunchReadsTheAppDefaults() {
        let preferences = PreferencesSnapshot(defaults: cleanDefaults())
        #expect(preferences.minutesGoal == 20)
        #expect(preferences.activeDays == Weekday.workWeek)
        #expect(preferences.activityMode == .walking)
    }

    /// A wake can come before the first launch of a build that knows the
    /// favourite sports: the mode an older build stored is the answer, and
    /// the wake writes nothing.
    @Test func aWakeReadsAnOlderBuildsModeWithoutWriting() {
        let defaults = cleanDefaults()
        defaults.set("running", forKey: "preferences.activityMode")
        let preferences = PreferencesSnapshot(defaults: defaults)
        #expect(preferences.favoriteSports == [.running])
        #expect(preferences.activityMode == .running)
        #expect(defaults.object(forKey: "preferences.favoriteSports") == nil)
        #expect(defaults.object(forKey: "preferences.schemaVersion") == nil)
    }
}
