import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// What the users' stored preferences depend on, pinned as literals: every
/// `UserDefaults` key, the type stored under it, the value read when it was
/// never written, and the keys iCloud's key-value store carries.
///
/// A key, a type or a default that moves here is a setting lost or changed for
/// everyone who already has the app. The literals are the reference: they are
/// never derived from the code they check.
@Suite("Preferences characterisation")
struct PreferencesCharacterisationTests {
    // MARK: - Keys and stored types

    @Test("Every setting is stored under its key, with its type")
    func keysAndStoredTypes() throws {
        let defaults = try cleanDefaults()
        let preferences = withDependencies {
            $0.date.now = Date(timeIntervalSince1970: 1_800_000_000)
        } operation: {
            UserPreferences(defaults: defaults)
        }
        Self.writeEverySetting(to: preferences)

        let expected: [String: Stored] = [
            "preferences.activeDays": .integer(0b110_0101),
            "preferences.streakPauses": .strings(["2026-12-28/2026-12-30"]),
            "preferences.streakGapAnswered": .string("2026-12-27"),
            "preferences.walkWindowStart": .integer(435),
            "preferences.walkWindowEnd": .integer(500),
            "preferences.timeSlotEnabled": .boolean(true),
            "preferences.eveningReminderTime": .integer(1_170),
            "preferences.minutesGoal": .integer(45),
            "preferences.stepsGoal": .integer(9_500),
            "preferences.hasCompletedOnboarding": .boolean(true),
            "preferences.notificationsEnabled": .boolean(false),
            "preferences.themeMode": .string("dark"),
            "preferences.sharedRouteDisplay": .string("hiddenEnds"),
            "preferences.hydrationEnabled": .boolean(false),
            "preferences.hydrationGoalML": .integer(2_600),
            "preferences.hydrationGlassML": .integer(330),
            "preferences.hydrationRemindersEnabled": .boolean(true),
            "preferences.hydrationWindowStart": .integer(480),
            "preferences.hydrationWindowEnd": .integer(1_230),
            "preferences.hydrationIntervalMinutes": .integer(90),
            "preferences.hydrationSnoozeMinutes": .integer(25),
            "preferences.activityMode": .string("both"),
            "preferences.favoriteSports": .strings(["running", "walking"]),
            "preferences.schemaVersion": .integer(1),
            "preferences.recapNotificationsEnabled": .boolean(false),
            "preferences.sessionNotificationsEnabled": .boolean(false),
            "preferences.pausesRidesAtStops": .boolean(false),
            "preferences.announcesKilometres": .boolean(true),
            "debug.recordsDetectionTraces": .boolean(true),
            "lockScreen.hidesFigures": .boolean(true),
        ]
        for (key, stored) in expected {
            #expect(Stored(defaults.object(forKey: key)) == stored, "\(key)")
        }
        // The last sport is JSON under its key, and this iPhone's alone.
        let lastSport = try #require(defaults.data(forKey: "preferences.lastSport"))
        #expect(try JSONDecoder().decode(LastSport.self, from: lastSport).sport == .running)
    }

    /// The onboarding leaves an accepted default on disk this way (#219).
    @Test("A setting given the value it already has is still stored")
    func unchangedValueIsStored() throws {
        let defaults = try cleanDefaults()
        let preferences = UserPreferences(defaults: defaults)
        #expect(defaults.object(forKey: "preferences.activityMode") == nil)
        #expect(defaults.object(forKey: "preferences.minutesGoal") == nil)

        preferences.favoriteSports = [.walking]
        preferences.minutesGoal = 20

        #expect(Stored(defaults.object(forKey: "preferences.activityMode")) == .string("walking"))
        #expect(Stored(defaults.object(forKey: "preferences.minutesGoal")) == .integer(20))
    }

    // MARK: - Defaults

    @Test("A new install reads the documented defaults")
    func newInstallDefaults() throws {
        let preferences = UserPreferences(defaults: try cleanDefaults())

        #expect(preferences.hasCompletedOnboarding == false)
        // The two settings whose default depends on the installation.
        #expect(preferences.hydrationEnabled == true)
        #expect(preferences.timeSlotEnabled == false)
        Self.expectSharedDefaults(preferences)
    }

    @Test("An install set up before a setting existed reads its own defaults")
    func existingInstallDefaults() throws {
        let defaults = try cleanDefaults()
        defaults.set(true, forKey: "preferences.hasCompletedOnboarding")
        let preferences = UserPreferences(defaults: defaults)

        #expect(preferences.hasCompletedOnboarding == true)
        #expect(preferences.hydrationEnabled == false)
        #expect(preferences.timeSlotEnabled == true)
        Self.expectSharedDefaults(preferences)
    }

    // MARK: - A v1.74.1 defaults domain

    @Test("A v1.74.1 defaults domain loads to the same values")
    func referenceDomainLoads() throws {
        let defaults = try cleanDefaults()
        try Self.load(Self.fullDomain, into: defaults)

        let preferences = UserPreferences(defaults: defaults)

        #expect(preferences.activeDays == [.monday, .wednesday, .saturday, .sunday])
        #expect(preferences.walkWindowStart == TimeOfDay(hour: 7, minute: 15))
        #expect(preferences.walkWindowEnd == TimeOfDay(hour: 8, minute: 20))
        #expect(preferences.timeSlotEnabled == true)
        #expect(preferences.timeSlot == TimeOfDay(hour: 7, minute: 15)...TimeOfDay(hour: 8, minute: 20))
        #expect(preferences.eveningReminderTime == TimeOfDay(hour: 19, minute: 30))
        #expect(preferences.minutesGoal == 45)
        #expect(preferences.stepsGoal == 9_500)
        #expect(preferences.hasCompletedOnboarding == true)
        #expect(preferences.notificationsEnabled == false)
        #expect(preferences.themeMode == .dark)
        #expect(preferences.sharedRouteDisplay == .hiddenEnds)
        #expect(preferences.hydrationEnabled == true)
        #expect(preferences.hydrationGoalML == 2_600)
        #expect(preferences.hydrationGlassML == 330)
        #expect(preferences.hydrationRemindersEnabled == true)
        #expect(preferences.hydrationWindowStart == TimeOfDay(hour: 8, minute: 0))
        #expect(preferences.hydrationWindowEnd == TimeOfDay(hour: 20, minute: 30))
        #expect(preferences.hydrationIntervalMinutes == 90)
        #expect(preferences.hydrationSnoozeMinutes == 25)
        #expect(preferences.favoriteSports == [.walking, .running])
        #expect(preferences.activityMode == .both)
        #expect(preferences.recapNotificationsEnabled == false)
        #expect(preferences.sessionNotificationsEnabled == false)
        #expect(preferences.pausesRidesAtStops == false)
        #expect(preferences.announcesKilometres == true)
        #expect(preferences.recordsDetectionTraces == true)
        #expect(preferences.lastSport?.sport == .running)

        // Loading changes no stored value and removes none.
        let reference = try Self.dictionary(Self.fullDomain)
        for (key, value) in reference {
            #expect(Stored(defaults.object(forKey: key)) == Stored(value), "\(key)")
        }
    }

    @Test("A v1.74.1 domain from before the favourite sports keeps its mode, its slot and no hydration")
    func sparseReferenceDomainLoads() throws {
        let defaults = try cleanDefaults()
        try Self.load(Self.sparseDomain, into: defaults)

        let preferences = UserPreferences(defaults: defaults)

        #expect(preferences.hasCompletedOnboarding == true)
        #expect(preferences.minutesGoal == 30)
        #expect(preferences.favoriteSports == [.running])
        #expect(preferences.activityMode == .running)
        #expect(preferences.hydrationEnabled == false)
        #expect(preferences.timeSlot == TimeOfDay(hour: 12, minute: 0)...TimeOfDay(hour: 13, minute: 30))
        #expect(preferences.stepsGoal == 6_000)
        #expect(preferences.notificationsEnabled == true)
        // The favourites are written from the mode, which stays for older builds.
        #expect(defaults.stringArray(forKey: "preferences.favoriteSports") == ["running"])
        #expect(defaults.string(forKey: "preferences.activityMode") == "running")
        #expect(defaults.integer(forKey: "preferences.schemaVersion") == 1)
        #expect(defaults.integer(forKey: "preferences.minutesGoal") == 30)
        #expect(defaults.integer(forKey: "preferences.walkWindowStart") == 720)
    }

    // MARK: - iCloud

    @Test("iCloud carries these keys, and no other")
    func syncedKeys() {
        let expected: Set<String> = [
            "preferences.activeDays",
            "preferences.streakPauses",
            "preferences.streakGapAnswered",
            "preferences.walkWindowStart",
            "preferences.walkWindowEnd",
            "preferences.timeSlotEnabled",
            "preferences.eveningReminderTime",
            "preferences.minutesGoal",
            "preferences.stepsGoal",
            "preferences.notificationsEnabled",
            "preferences.themeMode",
            "preferences.sharedRouteDisplay",
            "preferences.hydrationEnabled",
            "preferences.hydrationGoalML",
            "preferences.hydrationGlassML",
            "preferences.hydrationRemindersEnabled",
            "preferences.hydrationWindowStart",
            "preferences.hydrationWindowEnd",
            "preferences.hydrationIntervalMinutes",
            "preferences.hydrationSnoozeMinutes",
            "preferences.activityMode",
            "preferences.favoriteSports",
            "preferences.schemaVersion",
            "preferences.recapNotificationsEnabled",
            "preferences.sessionNotificationsEnabled",
            "preferences.pausesRidesAtStops",
            "preferences.announcesKilometres",
        ]
        #expect(Set(PreferenceKeys.synced) == expected)
        #expect(PreferenceKeys.synced.count == expected.count)
        #expect(CloudSettingsSync.modifiedAtKey == "preferences.modifiedAt")
        // Not a setting: the stamp of the sends made one key at a time (#1720).
        #expect(CloudFieldSync.sentAtKey == "preferences.fieldsSentAt")
    }
}

// MARK: - Reference

extension PreferencesCharacterisationTests {
    /// A stored value with its property-list type: a Boolean is not an integer.
    enum Stored: Equatable, CustomStringConvertible {
        case absent
        case boolean(Bool)
        case integer(Int)
        case string(String)
        case strings([String])
        case other(String)

        init(_ object: Any?) {
            switch object {
            case nil:
                self = .absent
            case let number as NSNumber:
                self = CFGetTypeID(number) == CFBooleanGetTypeID() ? .boolean(number.boolValue) : .integer(number.intValue)
            case let string as String:
                self = .string(string)
            case let strings as [String]:
                self = .strings(strings)
            case let object?:
                self = .other(String(describing: type(of: object)))
            }
        }

        var description: String {
            switch self {
            case .absent: "absent"
            case .boolean(let value): "Bool \(value)"
            case .integer(let value): "Int \(value)"
            case .string(let value): "String \(value)"
            case .strings(let value): "[String] \(value)"
            case .other(let type): type
            }
        }
    }

    /// The defaults that do not depend on the installation.
    static func expectSharedDefaults(_ preferences: UserPreferences) {
        #expect(preferences.activeDays == [.monday, .tuesday, .wednesday, .thursday, .friday])
        #expect(preferences.walkWindowStart == TimeOfDay(hour: 11, minute: 30))
        #expect(preferences.walkWindowEnd == TimeOfDay(hour: 13, minute: 30))
        #expect(preferences.eveningReminderTime == TimeOfDay(hour: 18, minute: 0))
        #expect(preferences.minutesGoal == 20)
        #expect(preferences.stepsGoal == 6_000)
        #expect(preferences.notificationsEnabled == true)
        #expect(preferences.themeMode == .system)
        #expect(preferences.sharedRouteDisplay == .fullMap)
        #expect(preferences.hydrationGoalML == 2_000)
        #expect(preferences.hydrationGlassML == 250)
        #expect(preferences.hydrationRemindersEnabled == false)
        #expect(preferences.hydrationWindowStart == TimeOfDay(hour: 9, minute: 0))
        #expect(preferences.hydrationWindowEnd == TimeOfDay(hour: 21, minute: 0))
        #expect(preferences.hydrationIntervalMinutes == 120)
        #expect(preferences.hydrationSnoozeMinutes == 15)
        #expect(preferences.favoriteSports == [.walking])
        #expect(preferences.activityMode == .walking)
        #expect(preferences.lastSport == nil)
        #expect(preferences.recapNotificationsEnabled == true)
        #expect(preferences.sessionNotificationsEnabled == true)
        #expect(preferences.pausesRidesAtStops == true)
        #expect(preferences.announcesKilometres == false)
        #expect(preferences.hidesFiguresWhenLocked == false)
        #expect(preferences.recordsDetectionTraces == false)
    }

    /// Every setting set to a value that is not its default.
    static func writeEverySetting(to preferences: UserPreferences) {
        preferences.activeDays = [.monday, .wednesday, .saturday, .sunday]
        preferences.walkWindowStart = TimeOfDay(hour: 7, minute: 15)
        preferences.walkWindowEnd = TimeOfDay(hour: 8, minute: 20)
        preferences.timeSlotEnabled = true
        preferences.eveningReminderTime = TimeOfDay(hour: 19, minute: 30)
        preferences.minutesGoal = 45
        preferences.stepsGoal = 9_500
        preferences.hasCompletedOnboarding = true
        preferences.notificationsEnabled = false
        preferences.themeMode = .dark
        preferences.sharedRouteDisplay = .hiddenEnds
        preferences.hydrationEnabled = false
        preferences.hydrationGoalML = 2_600
        preferences.hydrationGlassML = 330
        preferences.hydrationRemindersEnabled = true
        preferences.hydrationWindowStart = TimeOfDay(hour: 8, minute: 0)
        preferences.hydrationWindowEnd = TimeOfDay(hour: 20, minute: 30)
        preferences.hydrationIntervalMinutes = 90
        preferences.hydrationSnoozeMinutes = 25
        preferences.favoriteSports = [.walking, .running]
        preferences.recapNotificationsEnabled = false
        preferences.sessionNotificationsEnabled = false
        preferences.streakPauses = ["2026-12-28/2026-12-30"].compactMap(StreakPause.init(text:))
        preferences.streakGapAnswered = CalendarDay(text: "2026-12-27")
        preferences.pausesRidesAtStops = false
        preferences.announcesKilometres = true
        preferences.recordsDetectionTraces = true
        preferences.hidesFiguresWhenLocked = true
        preferences.recordStart(of: .running)
    }

    /// The preferences of an iPhone on v1.74.1 whose owner changed every
    /// setting, as its defaults domain holds them.
    static let fullDomain = """
    {
      "preferences.activeDays": 101,
      "preferences.walkWindowStart": 435,
      "preferences.walkWindowEnd": 500,
      "preferences.timeSlotEnabled": true,
      "preferences.eveningReminderTime": 1170,
      "preferences.minutesGoal": 45,
      "preferences.stepsGoal": 9500,
      "preferences.hasCompletedOnboarding": true,
      "preferences.notificationsEnabled": false,
      "preferences.themeMode": "dark",
      "preferences.sharedRouteDisplay": "hiddenEnds",
      "preferences.hydrationEnabled": true,
      "preferences.hydrationGoalML": 2600,
      "preferences.hydrationGlassML": 330,
      "preferences.hydrationRemindersEnabled": true,
      "preferences.hydrationWindowStart": 480,
      "preferences.hydrationWindowEnd": 1230,
      "preferences.hydrationIntervalMinutes": 90,
      "preferences.hydrationSnoozeMinutes": 25,
      "preferences.activityMode": "both",
      "preferences.favoriteSports": ["running", "walking"],
      "preferences.schemaVersion": 1,
      "preferences.recapNotificationsEnabled": false,
      "preferences.sessionNotificationsEnabled": false,
      "preferences.pausesRidesAtStops": false,
      "preferences.announcesKilometres": true,
      "preferences.modifiedAt": 1798000000.5,
      "debug.recordsDetectionTraces": true
    }
    """

    /// An iPhone set up before the favourite sports, hydration and the
    /// optional time slot, whose owner changed only the goal, the mode and the
    /// slot's start.
    static let sparseDomain = """
    {
      "preferences.hasCompletedOnboarding": true,
      "preferences.minutesGoal": 30,
      "preferences.activityMode": "running",
      "preferences.walkWindowStart": 720
    }
    """

    static func dictionary(_ json: String) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8))
        return try #require(object as? [String: Any])
    }

    /// Fills `defaults` with the domain, and the last sport as v1.74.1 stores it.
    static func load(_ json: String, into defaults: UserDefaults) throws {
        for (key, value) in try dictionary(json) { defaults.set(value, forKey: key) }
        guard json == fullDomain else { return }
        let lastSport = #"{"sport":"running","startedAt":800000000}"#
        defaults.set(Data(lastSport.utf8), forKey: "preferences.lastSport")
    }

    private func cleanDefaults() throws -> UserDefaults {
        let suiteName = "preferences-characterisation-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
