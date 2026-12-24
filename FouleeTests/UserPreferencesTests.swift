import Clocks
import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite("UserPreferences")
struct UserPreferencesTests {
    @Test("Fresh defaults expose the documented onboarding values")
    func defaults() {
        let prefs = UserPreferences(defaults: cleanDefaults())

        #expect(prefs.activeDays == Weekday.workWeek)
        #expect(prefs.walkWindowStart == .middayWindowStart)
        #expect(prefs.walkWindowEnd == .middayWindowEnd)
        #expect(prefs.minutesGoal == 20)
        #expect(prefs.stepsGoal == 6_000)
        #expect(prefs.hasCompletedOnboarding == false)
        // Issue #219: an install that never wrote the key must read walking,
        // so shipping the running work moves nobody off their current app.
        #expect(prefs.activityMode == .walking)
    }

    /// Issue #329: on for a new install, reminders still off.
    @Test("A new install starts with hydration on and its reminders off")
    func newInstallHydration() {
        let defaults = cleanDefaults()
        let prefs = UserPreferences(defaults: defaults)
        #expect(prefs.hydrationEnabled)
        #expect(prefs.hydrationRemindersEnabled == false)

        // Still on after onboarding completes and the app relaunches: the
        // default was written, not merely assumed.
        prefs.hasCompletedOnboarding = true
        #expect(UserPreferences(defaults: defaults).hydrationEnabled)
    }

    /// An install that finished onboarding before this change keeps what it
    /// had, even though it never wrote the key.
    @Test("An existing install that never touched hydration keeps it off")
    func existingInstallUnchanged() {
        let defaults = cleanDefaults()
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        #expect(UserPreferences(defaults: defaults).hydrationEnabled == false)
    }

    @Test("A choice already made is kept, whatever it was", arguments: [true, false])
    func explicitChoiceKept(choice: Bool) {
        let defaults = cleanDefaults()
        defaults.set(choice, forKey: "preferences.hydrationEnabled")
        #expect(UserPreferences(defaults: defaults).hydrationEnabled == choice)
    }

    /// #929: a new install starts without a time slot, and keeps none once
    /// onboarding completes and the app relaunches.
    @Test("A new install starts without a time slot")
    func newInstallHasNoTimeSlot() {
        let defaults = cleanDefaults()
        let prefs = UserPreferences(defaults: defaults)
        #expect(prefs.timeSlot == nil)

        prefs.hasCompletedOnboarding = true
        #expect(UserPreferences(defaults: defaults).timeSlot == nil)
    }

    /// #929: an update changes nothing for someone already set up.
    @Test("An existing install keeps its time slot after the update")
    func existingInstallKeepsTimeSlot() throws {
        let defaults = cleanDefaults()
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        defaults.set(TimeOfDay(hour: 12, minute: 15).rawMinutes, forKey: "preferences.walkWindowStart")
        defaults.set(TimeOfDay(hour: 13, minute: 0).rawMinutes, forKey: "preferences.walkWindowEnd")

        let slot = try #require(UserPreferences(defaults: defaults).timeSlot)

        #expect(slot == TimeOfDay(hour: 12, minute: 15)...TimeOfDay(hour: 13, minute: 0))
        // Read, not written: the existing keys are all there is.
        #expect(defaults.object(forKey: "preferences.timeSlotEnabled") == nil)
    }

    @Test("Turning the time slot off keeps its hours for when it comes back")
    func timeSlotOffKeepsHours() throws {
        let defaults = cleanDefaults()
        let first = UserPreferences(defaults: defaults)
        first.timeSlotEnabled = true
        first.walkWindowStart = TimeOfDay(hour: 7, minute: 0)
        first.walkWindowEnd = TimeOfDay(hour: 8, minute: 0)
        first.timeSlotEnabled = false

        let second = UserPreferences(defaults: defaults)
        #expect(second.timeSlot == nil)
        #expect(defaults.integer(forKey: "preferences.walkWindowStart") == TimeOfDay(hour: 7, minute: 0).rawMinutes)

        second.timeSlotEnabled = true
        let slot = try #require(second.timeSlot)
        #expect(slot == TimeOfDay(hour: 7, minute: 0)...TimeOfDay(hour: 8, minute: 0))
    }

    @Test("A start moved past the end never gives an inverted slot")
    func slotNeverInverted() throws {
        let prefs = UserPreferences(defaults: cleanDefaults())
        prefs.timeSlotEnabled = true
        prefs.walkWindowStart = TimeOfDay(hour: 18, minute: 30)

        let slot = try #require(prefs.timeSlot)
        #expect(slot.lowerBound == TimeOfDay(hour: 18, minute: 30))
        #expect(slot.upperBound == TimeOfDay(hour: 19, minute: 30))
    }

    @Test("The time slot switch follows the other iPhones through iCloud")
    func timeSlotSyncs() {
        let cloud = cleanDefaults()
        let prefs = onboarded(cloud: cloud)
        prefs.timeSlotEnabled = true
        prefs.syncWithCloud()
        #expect(cloud.object(forKey: "preferences.timeSlotEnabled") as? Bool == true)

        cloud.set(false, forKey: "preferences.timeSlotEnabled")
        cloud.set(2_000.0, forKey: CloudSettingsSync.modifiedAtKey)
        prefs.syncWithCloud()

        #expect(prefs.timeSlot == nil)
    }

    @Test("A reset leaves no time slot, as on a new install")
    func resetRemovesTimeSlot() {
        let prefs = withDependencies {
            $0.outingMerges = OutingMergeClient(read: { [] }, write: { _ in })
        } operation: {
            UserPreferences(defaults: cleanDefaults())
        }
        prefs.hasCompletedOnboarding = true
        prefs.timeSlotEnabled = true

        prefs.reset()

        #expect(prefs.timeSlot == nil)
    }

    @Test("Edits round-trip through UserDefaults across instances")
    func roundTrip() {
        let defaults = cleanDefaults()
        let first = UserPreferences(defaults: defaults)
        first.activeDays = [.monday, .wednesday, .friday]
        first.walkWindowStart = TimeOfDay(hour: 12, minute: 15)
        first.walkWindowEnd = TimeOfDay(hour: 13, minute: 0)
        first.minutesGoal = 30
        first.stepsGoal = 8_000
        first.hasCompletedOnboarding = true
        first.notificationsEnabled = false
        first.themeMode = .dark
        first.activityMode = .both

        let second = UserPreferences(defaults: defaults)
        #expect(second.activeDays == [.monday, .wednesday, .friday])
        #expect(second.walkWindowStart == TimeOfDay(hour: 12, minute: 15))
        #expect(second.walkWindowEnd == TimeOfDay(hour: 13, minute: 0))
        #expect(second.minutesGoal == 30)
        #expect(second.stepsGoal == 8_000)
        #expect(second.hasCompletedOnboarding == true)
        #expect(second.notificationsEnabled == false)
        #expect(second.themeMode == .dark)
        #expect(second.activityMode == .both)
    }

    /// #220 puts a picker on this preference, so all three of its cases now
    /// reach `UserDefaults` — the round-trip above only ever exercised `.both`.
    @Test("Every activity mode survives a relaunch")
    func activityModeRoundTripsForEveryCase() {
        for mode in ActivityMode.allCases {
            let defaults = cleanDefaults()
            UserPreferences(defaults: defaults).activityMode = mode
            #expect(UserPreferences(defaults: defaults).activityMode == mode)
        }
    }

    @Test("Notifications default to enabled and theme to system")
    func defaultsForNewFields() {
        let prefs = UserPreferences(defaults: cleanDefaults())
        #expect(prefs.notificationsEnabled == true)
        #expect(prefs.themeMode == .system)
    }

    @Test("Weekday bitmask round-trips for every subset")
    func bitmaskRoundTrip() {
        for index in 0..<128 {
            let original = Set<Weekday>(bitmask: index)
            #expect(original.bitmask == index)
        }
    }

    @Test("TimeOfDay rawMinutes is reversible")
    func timeOfDayRoundTrip() {
        for hour in 0..<24 {
            for minute in stride(from: 0, to: 60, by: 5) {
                let original = TimeOfDay(hour: hour, minute: minute)
                let reconstructed = TimeOfDay(rawMinutes: original.rawMinutes)
                #expect(reconstructed == original)
            }
        }
    }

    /// Issue #395: a window saved before the pickers were bounded can end
    /// before it starts. It is corrected when read, by the screens and by
    /// the schedulers of a background wake alike, and nothing is written.
    @Test("An inverted window is corrected when read, for the wakes too, without a write")
    func invertedWindowCorrected() {
        let defaults = cleanDefaults()
        defaults.set(TimeOfDay(hour: 14, minute: 0).rawMinutes, forKey: "preferences.walkWindowStart")
        defaults.set(TimeOfDay(hour: 12, minute: 0).rawMinutes, forKey: "preferences.walkWindowEnd")
        defaults.set(TimeOfDay(hour: 20, minute: 0).rawMinutes, forKey: "preferences.hydrationWindowStart")
        defaults.set(TimeOfDay(hour: 20, minute: 0).rawMinutes, forKey: "preferences.hydrationWindowEnd")

        let prefs = UserPreferences(defaults: defaults)

        #expect(prefs.walkWindowEnd == TimeOfDay(hour: 15, minute: 0))
        #expect(prefs.hydrationWindowEnd == TimeOfDay(hour: 21, minute: 0))
        let wake = PreferencesSnapshot(defaults: defaults)
        #expect(wake.walkWindowEnd == TimeOfDay(hour: 15, minute: 0))
        #expect(wake.hydrationWindowEnd == TimeOfDay(hour: 21, minute: 0))
        #expect(defaults.integer(forKey: "preferences.walkWindowEnd") == TimeOfDay(hour: 12, minute: 0).rawMinutes)
    }

    @Test("A valid window is left alone, a late one capped before midnight")
    func validEnd() {
        let start = TimeOfDay(hour: 11, minute: 30)
        #expect(TimeOfDay.validEnd(TimeOfDay(hour: 11, minute: 35), after: start) == TimeOfDay(hour: 11, minute: 35))
        #expect(TimeOfDay.validEnd(TimeOfDay(hour: 11, minute: 34), after: start) == TimeOfDay(hour: 12, minute: 30))
        let late = TimeOfDay(hour: 23, minute: 30)
        #expect(TimeOfDay.validEnd(TimeOfDay(hour: 8, minute: 0), after: late) == TimeOfDay(hour: 23, minute: 59))
    }

    /// Issue #616: a change goes to iCloud stamped, the onboarding flag stays.
    @Test("A change is sent to iCloud with its time, the onboarding flag is not")
    func changeReachesCloud() {
        let cloud = cleanDefaults()
        let prefs = onboarded(cloud: cloud)
        // The first sync of an install set up fills iCloud, under the oldest stamp.
        #expect(cloud.object(forKey: CloudSettingsSync.modifiedAtKey) as? Double == 0)

        prefs.minutesGoal = 35
        prefs.syncWithCloud()

        #expect(cloud.object(forKey: "preferences.minutesGoal") as? Int == 35)
        #expect(cloud.object(forKey: CloudSettingsSync.modifiedAtKey) as? Double == 1_000)
        #expect(cloud.object(forKey: "preferences.hasCompletedOnboarding") == nil)
    }

    @Test("Settings changed on another iPhone show here, and are not sent back")
    func cloudChangeApplied() {
        let cloud = cleanDefaults()
        let prefs = onboarded(cloud: cloud)
        prefs.minutesGoal = 35
        prefs.syncWithCloud()
        cloud.set(45, forKey: "preferences.minutesGoal")
        cloud.set(ThemeMode.dark.rawValue, forKey: "preferences.themeMode")
        cloud.set(2_000.0, forKey: CloudSettingsSync.modifiedAtKey)

        prefs.syncWithCloud()

        #expect(prefs.minutesGoal == 45)
        #expect(prefs.themeMode == .dark)
        #expect(cloud.object(forKey: CloudSettingsSync.modifiedAtKey) as? Double == 2_000)
    }

    /// Issue #618: Réglages › Réinitialiser.
    @Test("A reset brings back a new install's settings, undoes the merges and sends the reset to iCloud")
    func resetClearsEverything() {
        let cloud = cleanDefaults()
        let written = LockedRef<[OutingMerge]?>(nil)
        let prefs = withDependencies {
            $0.date.now = Date(timeIntervalSince1970: 1_000)
            $0.continuousClock = TestClock()
            $0.outingMerges = OutingMergeClient(read: { [] }, write: { written.set($0) })
        } operation: {
            UserPreferences(defaults: cleanDefaults(), cloud: cloud)
        }
        prefs.hasCompletedOnboarding = true
        prefs.minutesGoal = 35
        prefs.themeMode = .dark
        prefs.hydrationEnabled = false

        prefs.reset()

        #expect(prefs.hasCompletedOnboarding == false)
        #expect(prefs.minutesGoal == 20)
        #expect(prefs.themeMode == .system)
        #expect(prefs.hydrationEnabled)
        #expect(written.value == [])
        // A new install's values, written out: every iPhone reads the same.
        #expect(cloud.object(forKey: "preferences.minutesGoal") as? Int == 20)
        #expect(cloud.object(forKey: "preferences.themeMode") as? String == "system")
        #expect(cloud.object(forKey: "preferences.hydrationEnabled") as? Bool == true)
        #expect(cloud.object(forKey: "preferences.timeSlotEnabled") as? Bool == false)
        #expect(cloud.object(forKey: CloudSettingsSync.modifiedAtKey) as? Double == 1_000)
    }

    /// #731: an install that stored only the mode keeps its choice as
    /// favourite sports, and every change still writes the mode older builds
    /// read.
    @Test("A pre-#731 install keeps its mode as favourite sports")
    func legacyModeBecomesFavoriteSports() {
        let defaults = cleanDefaults()
        defaults.set("running", forKey: "preferences.activityMode")

        let preferences = UserPreferences(defaults: defaults)

        #expect(preferences.favoriteSports == [.running])
        #expect(preferences.activityMode == .running)
        #expect(defaults.stringArray(forKey: "preferences.favoriteSports") == ["running"])

        preferences.activityMode = .both
        #expect(defaults.stringArray(forKey: "preferences.favoriteSports") == ["running", "walking"])
        #expect(defaults.string(forKey: "preferences.activityMode") == "both")
    }

    private func cleanDefaults() -> UserDefaults {
        let suiteName = "foulee-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}

/// « Masquer les chiffres » (#717), apart for the suite's length.
extension UserPreferencesTests {
    @Test("« Masquer les chiffres » is off, kept in the app group and undone by a reset (#717)")
    func hidesFiguresWhenLocked() {
        let defaults = cleanDefaults()
        let appGroup = cleanDefaults()
        let prefs = withDependencies {
            $0.outingMerges = OutingMergeClient(read: { [] }, write: { _ in })
        } operation: {
            UserPreferences(defaults: defaults, appGroup: appGroup)
        }
        #expect(prefs.hidesFiguresWhenLocked == false)

        prefs.hidesFiguresWhenLocked = true

        #expect(LockScreenPrivacy.hidesFigures(in: appGroup))
        #expect(LockScreenPrivacy.hidesFigures(in: defaults) == false)
        #expect(UserPreferences(defaults: defaults, appGroup: appGroup).hidesFiguresWhenLocked)

        prefs.reset()

        #expect(prefs.hidesFiguresWhenLocked == false)
        #expect(LockScreenPrivacy.hidesFigures(in: appGroup) == false)
    }

    /// An install set up, at 1 000 s, whose first sync with `cloud` is done.
    private func onboarded(cloud: UserDefaults) -> UserPreferences {
        let defaults = cleanDefaults()
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        let prefs = withDependencies {
            $0.date.now = Date(timeIntervalSince1970: 1_000)
            $0.continuousClock = TestClock()
        } operation: {
            UserPreferences(defaults: defaults, cloud: cloud)
        }
        prefs.syncWithCloud()
        return prefs
    }
}
