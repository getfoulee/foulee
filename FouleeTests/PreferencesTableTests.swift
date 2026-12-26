import Clocks
import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The table of settings (#1584): every setting has its row, nothing is
/// written by a read, and iCloud carries one setting at a time.
@Suite("Preferences table")
struct PreferencesTableTests {
    /// Stands for iCloud's key-value store, and lists what was written to it.
    private final class CloudStore: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        var written: [String] = []

        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) {
            written.append(key)
            values[key] = value
        }
        func removeObject(forKey key: String) {
            written.append(key)
            values[key] = nil
        }
    }

    private let stamp = CloudSettingsSync.modifiedAtKey

    // MARK: - The table

    @Test("Every setting of the snapshot has a row, under a key of its own")
    func everySettingHasARow() throws {
        let defaults = try cleanDefaults().defaults
        PreferencesCharacterisationTests.writeEverySetting(to: preferences(defaults: defaults))

        let untouched = Self.settings(of: PreferencesSnapshot())
        let stored = Self.settings(of: PreferencesSnapshot(defaults: defaults))

        // A property without a row is never read: it would keep its default.
        for (name, value) in stored {
            #expect(value != untouched[name], "\(name) has no row in PreferencesSnapshot.fields")
        }
        #expect(PreferencesSnapshot.fields.count == stored.count)
        #expect(Set(PreferencesSnapshot.fields.map(\.key)).count == PreferencesSnapshot.fields.count)
    }

    @Test("A background wake reads every setting as the screens do")
    func wakeReadsWhatTheScreensRead() throws {
        let defaults = try cleanDefaults().defaults
        let preferences = preferences(defaults: defaults)
        #expect(PreferencesSnapshot(defaults: defaults) == preferences.snapshot)

        PreferencesCharacterisationTests.writeEverySetting(to: preferences)

        #expect(PreferencesSnapshot(defaults: defaults) == preferences.snapshot)
    }

    @Test("Reading the settings writes no default", arguments: [false, true])
    func readingWritesNothing(isSetUp: Bool) throws {
        let (defaults, suiteName) = try cleanDefaults()
        if isSetUp { defaults.set(true, forKey: "preferences.hasCompletedOnboarding") }
        // A window that ends before it starts is corrected in the value only.
        defaults.set(840, forKey: "preferences.walkWindowStart")
        defaults.set(720, forKey: "preferences.walkWindowEnd")
        let before = Set(try #require(defaults.persistentDomain(forName: suiteName)).keys)

        let preferences = UserPreferences(defaults: defaults)
        _ = PreferencesSnapshot(defaults: defaults)

        #expect(preferences.hydrationEnabled == !isSetUp)
        #expect(preferences.timeSlotEnabled == isSetUp)
        let after = try #require(defaults.persistentDomain(forName: suiteName))
        // The one write is the favourite sports' layout, the same everywhere.
        #expect(Set(after.keys).subtracting(before) == ["preferences.favoriteSports", "preferences.schemaVersion"])
        #expect(after["preferences.walkWindowEnd"] as? Int == 720)
    }

    @Test("A setting given the value it has is stored, and not sent to iCloud")
    func sameValueIsStoredNotSent() async throws {
        let cloud = CloudStore()
        let clock = TestClock()
        let preferences = try preferences(isSetUp: true, cloud: cloud, clock: clock)
        preferences.syncWithCloud()
        cloud.written = []

        preferences.minutesGoal = 20
        preferences.themeMode = .system
        await clock.advance(by: UserPreferences.cloudDelay)
        preferences.syncWithCloud()

        // On disk as before: an accepted default leaves its key (#219).
        #expect(preferences.defaults.object(forKey: "preferences.minutesGoal") as? Int == 20)
        #expect(preferences.defaults.string(forKey: "preferences.themeMode") == "system")
        #expect(cloud.written.isEmpty)
    }

    @Test("The end of the onboarding writes the settings whose default depends on the installation")
    func onboardingEndStoresInstallationDefaults() throws {
        let defaults = try cleanDefaults().defaults
        let preferences = UserPreferences(defaults: defaults)
        #expect(defaults.object(forKey: "preferences.hydrationEnabled") == nil)

        preferences.hasCompletedOnboarding = true

        #expect(defaults.object(forKey: "preferences.hydrationEnabled") as? Bool == true)
        #expect(defaults.object(forKey: "preferences.timeSlotEnabled") as? Bool == false)
    }

    // MARK: - iCloud

    @Test("A slider's steps go to iCloud once, as one key and the stamp")
    func sliderStepsGoOnce() async throws {
        let cloud = CloudStore()
        let clock = TestClock()
        let preferences = try preferences(isSetUp: true, cloud: cloud, clock: clock)
        preferences.syncWithCloud()
        cloud.written = []

        for goal in stride(from: 25, through: 45, by: 5) {
            preferences.minutesGoal = goal
            await clock.advance(by: .milliseconds(200))
        }
        #expect(cloud.written.isEmpty)

        await clock.advance(by: UserPreferences.cloudDelay)

        #expect(cloud.written == ["preferences.minutesGoal", stamp, CloudFieldSync.sentAtKey])
        #expect(cloud.values["preferences.minutesGoal"] as? Int == 45)
    }

    @Test("A setting changed just before the app is left is sent at the next sync, even by another launch")
    func pendingChangeSurvivesARelaunch() throws {
        let cloud = CloudStore()
        let (defaults, _) = try cleanDefaults()
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        let first = preferences(defaults: defaults, cloud: cloud, clock: TestClock())
        first.syncWithCloud()
        first.stepsGoal = 9_000
        cloud.written = []

        let relaunched = preferences(defaults: defaults, cloud: cloud, clock: TestClock())
        relaunched.syncWithCloud()

        #expect(cloud.written == ["preferences.stepsGoal", stamp, CloudFieldSync.sentAtKey])
        #expect(cloud.values["preferences.stepsGoal"] as? Int == 9_000)
    }

    @Test("Nothing goes to iCloud before the onboarding ends, then only what it chose")
    func nothingBeforeTheOnboardingEnds() async throws {
        // Another iPhone, set up before hydration and the optional time slot
        // existed: its set has neither key.
        let cloud = CloudStore()
        cloud.values = ["preferences.minutesGoal": 45, "preferences.themeMode": "dark", stamp: 500.0]
        let clock = TestClock()
        let preferences = try preferences(isSetUp: false, cloud: cloud, clock: clock)

        preferences.syncWithCloud()
        preferences.stepsGoal = 8_000
        await clock.advance(by: UserPreferences.cloudDelay)

        #expect(cloud.written.isEmpty)
        // The other iPhone's settings are here; this one's defaults stay
        // where that iPhone says nothing.
        #expect(preferences.minutesGoal == 45)
        #expect(preferences.themeMode == .dark)
        #expect(preferences.hydrationEnabled)
        #expect(preferences.timeSlot == nil)

        preferences.hasCompletedOnboarding = true
        await clock.advance(by: UserPreferences.cloudDelay)

        // The new iPhone neither switches the other's time slot off nor its
        // hydration on: it sends what its owner chose.
        #expect(cloud.written == ["preferences.stepsGoal", stamp, CloudFieldSync.sentAtKey])
        #expect(cloud.values["preferences.timeSlotEnabled"] == nil)
        #expect(cloud.values["preferences.hydrationEnabled"] == nil)
    }

    @Test("An install set up writes its resolved values, here and in an empty iCloud")
    func resolvedValuesForAnExistingInstall() throws {
        let cloud = CloudStore()
        let (defaults, _) = try cleanDefaults()
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        let preferences = preferences(defaults: defaults, cloud: cloud, clock: TestClock())

        preferences.syncWithCloud()

        // Never touched on this iPhone: off and on, as it has always read them.
        #expect(defaults.object(forKey: "preferences.hydrationEnabled") as? Bool == false)
        #expect(defaults.object(forKey: "preferences.timeSlotEnabled") as? Bool == true)
        #expect(cloud.values["preferences.hydrationEnabled"] as? Bool == false)
        #expect(cloud.values["preferences.timeSlotEnabled"] as? Bool == true)
        // Every key iCloud carries holds a value, the defaults included.
        for key in PreferenceKeys.synced {
            #expect(cloud.values[key] != nil, "\(key)")
        }
        #expect(cloud.values["preferences.hasCompletedOnboarding"] == nil)
        #expect(cloud.values[CloudFieldSync.pendingKey] == nil)
    }

    @Test("What iCloud brings is bounded by the table")
    func cloudValuesAreBounded() throws {
        let cloud = CloudStore()
        let preferences = try preferences(isSetUp: true, cloud: cloud, clock: TestClock())
        preferences.hydrationEnabled = true
        preferences.hydrationRemindersEnabled = true
        preferences.syncWithCloud()
        cloud.values["preferences.hydrationIntervalMinutes"] = 1
        cloud.values["preferences.minutesGoal"] = 600
        cloud.values["preferences.themeMode"] = "sepia"
        cloud.values["preferences.eveningReminderTime"] = 5_000
        cloud.values["preferences.activeDays"] = 1_000
        cloud.values["preferences.stepsGoal"] = "many"
        cloud.values[stamp] = 5_000.0

        preferences.syncWithCloud()

        #expect(preferences.hydrationIntervalMinutes == 20)
        #expect(preferences.minutesGoal == 60)
        #expect(preferences.themeMode == .system)
        #expect(preferences.eveningReminderTime == TimeOfDay(hour: 18, minute: 0))
        #expect(preferences.activeDays == Weekday.workWeek)
        #expect(preferences.stepsGoal == 6_000)
        // A reminder every minute would be 721 requests; iOS keeps 64.
        let plan = HydrationReminderScheduler.plan(
            for: preferences.snapshot,
            defaults: preferences.defaults,
            now: Date(timeIntervalSince1970: 1_000_000)
        )
        #expect(plan.requests.count <= 64)
    }

    @Test("Every setting another iPhone changed shows here without a relaunch")
    func everySyncedSettingReloads() throws {
        let cloud = CloudStore()
        let other = try preferences(isSetUp: true, cloud: cloud, clock: TestClock())
        let mine = try preferences(isSetUp: true, cloud: cloud, clock: TestClock())
        mine.syncWithCloud()

        PreferencesCharacterisationTests.writeEverySetting(to: other)
        other.syncWithCloud()
        mine.syncWithCloud()

        // All but what is the other iPhone's alone.
        var expected = other.snapshot
        expected.recordsDetectionTraces = false
        #expect(mine.snapshot == expected)
    }

    @Test("Two iPhones that changed different settings both keep them")
    func changesMergeKeyByKey() throws {
        let cloud = CloudStore()
        let first = try preferences(isSetUp: true, cloud: cloud, clock: TestClock())
        let second = try preferences(isSetUp: true, cloud: cloud, clock: TestClock())
        first.syncWithCloud()
        second.syncWithCloud()

        first.minutesGoal = 35
        second.themeMode = .dark
        second.syncWithCloud()
        first.syncWithCloud()
        second.syncWithCloud()

        for preferences in [first, second] {
            #expect(preferences.minutesGoal == 35)
            #expect(preferences.themeMode == .dark)
        }
    }

    @Test("A favourite sport only a newer build knows stays in iCloud")
    func unknownSportSurvives() throws {
        let cloud = CloudStore()
        let (defaults, _) = try cleanDefaults()
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        defaults.set(["curling", "walking"], forKey: "preferences.favoriteSports")
        defaults.set("walking", forKey: "preferences.activityMode")
        defaults.set(1, forKey: "preferences.schemaVersion")
        let preferences = preferences(defaults: defaults, cloud: cloud, clock: TestClock())

        preferences.syncWithCloud()
        preferences.favoriteSports = [.running]
        preferences.syncWithCloud()

        #expect(cloud.values["preferences.favoriteSports"] as? [String] == ["curling", "running"])
        #expect(cloud.values["preferences.activityMode"] as? String == "running")
    }
}

// MARK: - Fixtures

extension PreferencesTableTests {
    /// Each stored property of the snapshot, by name, as text.
    private static func settings(of snapshot: PreferencesSnapshot) -> [String: String] {
        var settings: [String: String] = [:]
        for child in Mirror(reflecting: snapshot).children {
            guard let name = child.label else { continue }
            settings[name] = String(describing: child.value)
        }
        return settings
    }

    private func cleanDefaults() throws -> (defaults: UserDefaults, suiteName: String) {
        let suiteName = "preferences-table-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return (defaults, suiteName)
    }

    private func preferences(isSetUp: Bool, cloud: CloudStore, clock: TestClock<Duration>) throws -> UserPreferences {
        let defaults = try cleanDefaults().defaults
        if isSetUp { defaults.set(true, forKey: "preferences.hasCompletedOnboarding") }
        return preferences(defaults: defaults, cloud: cloud, clock: clock)
    }

    private func preferences(
        defaults: UserDefaults,
        cloud: CloudStore? = nil,
        clock: TestClock<Duration> = TestClock()
    ) -> UserPreferences {
        withDependencies {
            $0.date.now = Date(timeIntervalSince1970: 1_000)
            $0.continuousClock = clock
        } operation: {
            UserPreferences(defaults: defaults, cloud: cloud)
        }
    }
}

/// The value the home's task is identified by.
@Suite("Preference inputs")
struct PreferenceInputsTests {
    @Test("The home's inputs follow what the home reads, and nothing else")
    func todayInputsFollowTheHome() {
        var preferences = PreferencesSnapshot()
        let before = TodayInputs(preferences, lastSport: nil)

        preferences.themeMode = .dark
        preferences.hydrationIntervalMinutes = 60
        preferences.notificationsEnabled = false
        #expect(TodayInputs(preferences, lastSport: nil) == before)

        preferences.minutesGoal = 45
        preferences.timeSlotEnabled = true
        let after = TodayInputs(preferences, lastSport: nil)
        #expect(after != before)
        #expect(after.slotStart == TimeOfDay.middayWindowStart)
        // The slot's end too: the home counts down to it.
        preferences.walkWindowEnd = TimeOfDay(hour: 15, minute: 0)
        #expect(TodayInputs(preferences, lastSport: nil) != after)
        #expect(TodayInputs(preferences, lastSport: nil).slotEnd == TimeOfDay(hour: 15, minute: 0))
        let started = LastSport(sport: .running, startedAt: Date(timeIntervalSince1970: 1_000))
        #expect(TodayInputs(preferences, lastSport: started) != after)
    }
}
