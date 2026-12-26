import Foundation
import Testing
@testable import FouleeDomain

/// The settings follow the other iPhones one key at a time (#1584).
@Suite("CloudFieldSync")
struct CloudFieldSyncTests {
    /// A key-value store that lists what was written to it.
    private final class Store: SettingsKeyValueStore {
        var values: [String: Any]
        var written: [String] = []

        init(_ values: [String: Any] = [:]) {
            self.values = values
        }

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

    private static let goal = "preferences.minutesGoal"
    private static let theme = "preferences.themeMode"
    private static let slot = "preferences.timeSlotEnabled"
    private let stamp = CloudSettingsSync.modifiedAtKey

    /// A goal within 10 to 60, a theme among three, a switch.
    private let fields = [
        CloudField(key: goal) { ($0 as? Int).map { min(max($0, 10), 60) } },
        CloudField(key: theme) { value in (value as? String).flatMap { ["light", "dark", "system"].contains($0) ? $0 : nil } },
        CloudField(key: slot) { $0 as? Bool },
    ]

    /// What this iPhone reads for every field, defaults included.
    private let resolved: [String: Any] = [goal: 20, theme: "system", slot: true]

    private func reconcile(
        local: Store,
        cloud: Store,
        resolved: [String: Any]? = nil,
        sends: Bool = true,
        at seconds: TimeInterval = 100
    ) -> CloudSettingsSync.Outcome {
        CloudFieldSync.reconcile(
            fields,
            local: local,
            cloud: cloud,
            resolved: resolved ?? self.resolved,
            sendingAt: sends ? Date(timeIntervalSince1970: seconds) : nil
        )
    }

    @Test("A change sends its key and the two stamps, and nothing else")
    func sendsOnlyTheChangedKey() {
        let local = Store([Self.goal: 35, Self.theme: "dark", Self.slot: true, stamp: 50.0])
        let cloud = Store([Self.goal: 20, Self.theme: "dark", Self.slot: true, stamp: 50.0])
        CloudFieldSync.markChanged([Self.goal], in: local)

        let outcome = reconcile(local: local, cloud: cloud, resolved: [Self.goal: 35, Self.theme: "dark", Self.slot: true])

        #expect(outcome == .pushed)
        #expect(cloud.written == [Self.goal, stamp, CloudFieldSync.sentAtKey])
        #expect(cloud.values[Self.goal] as? Int == 35)
        #expect(cloud.values[stamp] as? Double == 100)
        #expect(local.values[stamp] as? Double == 100)
        #expect(local.values[CloudFieldSync.pendingKey] == nil)
    }

    @Test("Nothing is sent while the onboarding runs, and the change waits for its end")
    func waitsForTheOnboarding() {
        let local = Store([Self.goal: 35])
        let cloud = Store([Self.goal: 45, Self.theme: "dark", stamp: 50.0])
        CloudFieldSync.markChanged([Self.goal], in: local)

        #expect(reconcile(local: local, cloud: cloud, sends: false) == .pulled)

        #expect(cloud.written.isEmpty)
        // What was chosen here stays; the rest follows the other iPhone.
        #expect(local.values[Self.goal] as? Int == 35)
        #expect(local.values[Self.theme] as? String == "dark")
        #expect(local.values[CloudFieldSync.pendingKey] as? [String] == [Self.goal])

        #expect(reconcile(local: local, cloud: cloud, resolved: [Self.goal: 35]) == .pushed)
        #expect(cloud.written == [Self.goal, stamp, CloudFieldSync.sentAtKey])
        #expect(cloud.values[Self.goal] as? Int == 35)
    }

    @Test("A new install's defaults never fill an empty iCloud")
    func newInstallDoesNotSeed() {
        let local = Store()
        let cloud = Store()

        #expect(reconcile(local: local, cloud: cloud, sends: false) == .unchanged)

        #expect(cloud.written.isEmpty)
        #expect(local.written.isEmpty)
    }

    @Test("An install set up fills an empty iCloud with every resolved value, under the oldest stamp")
    func seedsResolvedValues() {
        // Only the goal was ever written here: the rest is read by default.
        let local = Store([Self.goal: 30])
        let cloud = Store()

        let outcome = reconcile(local: local, cloud: cloud, resolved: [Self.goal: 30, Self.theme: "system", Self.slot: true])

        #expect(outcome == .pushed)
        #expect(cloud.values[Self.goal] as? Int == 30)
        #expect(cloud.values[Self.theme] as? String == "system")
        #expect(cloud.values[Self.slot] as? Bool == true)
        #expect(cloud.values[stamp] as? Double == 0)
        #expect(local.values[stamp] as? Double == 0)
    }

    @Test("A key iCloud does not hold leaves this iPhone's value alone")
    func absentKeyChangesNothing() {
        // An iPhone from before the switch never wrote it; this one has it off.
        let local = Store([Self.slot: false, Self.goal: 20])
        let cloud = Store([Self.goal: 45, stamp: 50.0])

        #expect(reconcile(local: local, cloud: cloud) == .pulled)

        #expect(local.values[Self.slot] as? Bool == false)
        #expect(local.values[Self.goal] as? Int == 45)
        // And this iPhone's value is not sent over the other's absence.
        #expect(cloud.written.isEmpty)
    }

    @Test("What comes from iCloud is brought within the field's bounds, or ignored")
    func boundsWhatComesFromCloud() {
        let local = Store([Self.theme: "light", Self.slot: true])
        let cloud = Store([Self.goal: 1, Self.theme: "sepia", Self.slot: "yes", stamp: 50.0])

        #expect(reconcile(local: local, cloud: cloud) == .pulled)

        #expect(local.values[Self.goal] as? Int == 10)
        #expect(local.values[Self.theme] as? String == "light")
        #expect(local.values[Self.slot] as? Bool == true)
        // The bounded value is this iPhone's reading: read again, nothing moves.
        local.written = []
        #expect(reconcile(local: local, cloud: cloud) == .unchanged)
        #expect(local.written.isEmpty)
        #expect(cloud.written.isEmpty)
    }

    @Test("Two iPhones that changed different settings both keep them")
    func changesOfTwoPhonesMerge() {
        // The other iPhone sent its theme; this one changed its goal meanwhile.
        let local = Store([Self.goal: 35, Self.theme: "light", stamp: 50.0])
        let cloud = Store([Self.goal: 20, Self.theme: "dark", stamp: 90.0])
        CloudFieldSync.markChanged([Self.goal], in: local)

        #expect(reconcile(local: local, cloud: cloud, resolved: [Self.goal: 35], at: 60) == .pulled)

        #expect(local.values[Self.theme] as? String == "dark")
        #expect(local.values[Self.goal] as? Int == 35)
        #expect(cloud.values[Self.goal] as? Int == 35)
        #expect(cloud.values[Self.theme] as? String == "dark")
        // Later than the other iPhone's stamp, though this clock is behind:
        // an iPhone that compares whole sets reads the change.
        #expect(cloud.values[stamp] as? Double == 91)
    }

    @Test("The same setting changed twice before it is sent waits once")
    func marksOnce() {
        let local = Store()
        CloudFieldSync.markChanged([Self.goal], in: local)
        CloudFieldSync.markChanged([Self.goal, Self.theme], in: local)
        #expect(local.values[CloudFieldSync.pendingKey] as? [String] == [Self.goal, Self.theme])
        local.written = []
        CloudFieldSync.markChanged([Self.theme], in: local)
        #expect(local.written.isEmpty)
    }

    @Test("A reset sends a new install's values, which the other iPhones read")
    func resetReachesOtherPhones() {
        let local = Store([Self.goal: 35, Self.theme: "dark", stamp: 50.0])
        let cloud = Store([Self.goal: 35, Self.theme: "dark", Self.slot: true, stamp: 50.0])
        let other = Store([Self.goal: 35, Self.theme: "dark", Self.slot: true, stamp: 50.0])
        CloudFieldSync.markChanged([Self.goal], in: local)
        let newInstall: [String: Any] = [Self.goal: 20, Self.theme: "system", Self.slot: false]

        CloudFieldSync.reset(fields, local: local, cloud: cloud, resolved: newInstall, now: Date(timeIntervalSince1970: 200))

        #expect(local.values[Self.goal] == nil)
        #expect(local.values[CloudFieldSync.pendingKey] == nil)
        #expect(cloud.values[Self.goal] as? Int == 20)
        #expect(cloud.values[Self.slot] as? Bool == false)
        #expect(cloud.values[stamp] as? Double == 200)
        #expect(reconcile(local: other, cloud: cloud) == .pulled)
        #expect(other.values[Self.goal] as? Int == 20)
        #expect(other.values[Self.theme] as? String == "system")
        #expect(other.values[Self.slot] as? Bool == false)
    }

    @Test("The store in memory keeps what it is given")
    func dictionaryStore() {
        let store = DictionaryKeyValueStore([Self.goal: 20])
        store.set("dark", forKey: Self.theme)
        store.removeObject(forKey: Self.goal)
        #expect(store.object(forKey: Self.theme) as? String == "dark")
        #expect(store.values.keys.sorted() == [Self.theme])
    }
}
