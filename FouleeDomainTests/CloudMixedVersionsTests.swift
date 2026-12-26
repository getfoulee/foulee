import Foundation
import Testing
@testable import FouleeDomain

/// An iPhone on v1.74.1 and one on this build, on the same iCloud account
/// (#1720): the code v1.74.1 ran is run against the same stores as
/// `CloudFieldSync`.
@Suite("Cloud sync beside v1.74.1")
struct CloudMixedVersionsTests {
    /// The settings sync of v1.74.1, copied from that tag's
    /// `CloudSettingsSync` and never to be edited: it moves the set whole,
    /// stamped, and the newer set wins whole.
    private enum SyncOf1741 {
        static let stamp = "preferences.modifiedAt"

        static func localDidChange(_ keys: [String], local: SettingsKeyValueStore, cloud: SettingsKeyValueStore, now: Date) {
            local.set(now.timeIntervalSince1970, forKey: stamp)
            copy(keys, from: local, to: cloud)
        }

        static func reset(_ keys: [String], local: SettingsKeyValueStore, cloud: SettingsKeyValueStore, now: Date) {
            for key in keys { local.removeObject(forKey: key) }
            localDidChange(keys, local: local, cloud: cloud, now: now)
        }

        static func reconcile(
            _ keys: [String],
            local: SettingsKeyValueStore,
            cloud: SettingsKeyValueStore,
            seeds: Bool
        ) -> CloudSettingsSync.Outcome {
            let localStamp = local.object(forKey: stamp) as? Double
            let cloudStamp = cloud.object(forKey: stamp) as? Double
            switch (localStamp, cloudStamp) {
            case (.none, .some):
                copy(keys, from: cloud, to: local)
                return .pulled
            case let (.some(mine), .some(theirs)) where theirs > mine:
                copy(keys, from: cloud, to: local)
                return .pulled
            case (.some, .none):
                copy(keys, from: local, to: cloud)
                return .pushed
            case let (.some(mine), .some(theirs)) where mine > theirs:
                copy(keys, from: local, to: cloud)
                return .pushed
            case (.none, .none) where seeds:
                local.set(0.0, forKey: stamp)
                copy(keys, from: local, to: cloud)
                return .pushed
            default:
                return .unchanged
            }
        }

        private static func copy(_ keys: [String], from source: SettingsKeyValueStore, to destination: SettingsKeyValueStore) {
            for key in keys + [stamp] {
                if let value = source.object(forKey: key) {
                    destination.set(value, forKey: key)
                } else {
                    destination.removeObject(forKey: key)
                }
            }
        }
    }

    private static let goal = "preferences.minutesGoal"
    private static let theme = "preferences.themeMode"
    private static let slot = "preferences.timeSlotEnabled"
    private static let keys = [goal, theme, slot]
    private let stamp = CloudSettingsSync.modifiedAtKey

    private let fields = [
        CloudField(key: goal) { ($0 as? Int).map { min(max($0, 10), 60) } },
        CloudField(key: theme) { value in (value as? String).flatMap { ["light", "dark", "system"].contains($0) ? $0 : nil } },
        CloudField(key: slot) { $0 as? Bool },
    ]

    /// Both iPhones and iCloud hold the same set, last sent by the old one.
    private let old = DictionaryKeyValueStore([goal: 20, theme: "dark", slot: true, CloudSettingsSync.modifiedAtKey: 50.0])
    private let new = DictionaryKeyValueStore([goal: 20, theme: "dark", slot: true, CloudSettingsSync.modifiedAtKey: 50.0])
    private let cloud = DictionaryKeyValueStore([goal: 20, theme: "dark", slot: true, CloudSettingsSync.modifiedAtKey: 50.0])

    /// The settings the new iPhone reads, as `UserPreferences` resolves them.
    private var resolved: [String: Any] {
        Dictionary(uniqueKeysWithValues: Self.keys.compactMap { key in new.object(forKey: key).map { (key, $0) } })
    }

    /// The new iPhone's sync, `seconds` after 1970.
    private func syncNew(at seconds: TimeInterval) -> CloudSettingsSync.Outcome {
        CloudFieldSync.reconcile(fields, local: new, cloud: cloud, resolved: resolved, sendingAt: Date(timeIntervalSince1970: seconds))
    }

    private func syncOld() -> CloudSettingsSync.Outcome {
        SyncOf1741.reconcile(Self.keys, local: old, cloud: cloud, seeds: true)
    }

    /// A setting changed on the new iPhone and sent.
    private func changeNew(_ key: String, to value: Any, at seconds: TimeInterval) {
        new.set(value, forKey: key)
        CloudFieldSync.markChanged([key], in: new)
        _ = syncNew(at: seconds)
    }

    /// A setting changed on the old iPhone, which sends its whole set.
    private func changeOld(_ key: String, to value: Any, at seconds: TimeInterval) {
        old.set(value, forKey: key)
        SyncOf1741.localDidChange(Self.keys, local: old, cloud: cloud, now: Date(timeIntervalSince1970: seconds))
    }

    @Test("A change made on this build reaches the iPhone on v1.74.1")
    func newReachesOld() {
        changeNew(Self.goal, to: 35, at: 100)

        #expect(syncOld() == .pulled)
        #expect(old.object(forKey: Self.goal) as? Int == 35)
        #expect(old.object(forKey: Self.theme) as? String == "dark")
    }

    @Test("A change made on v1.74.1 reaches this build, which sends nothing back")
    func oldReachesNew() {
        changeOld(Self.theme, to: "light", at: 100)

        #expect(syncNew(at: 110) == .pulled)
        #expect(new.object(forKey: Self.theme) as? String == "light")
        #expect(syncOld() == .unchanged)
        #expect(syncNew(at: 120) == .unchanged)
    }

    @Test("A whole set v1.74.1 sent late, older than this iPhone's, overwrites nothing: this iPhone's set goes back up")
    func lateWholeSetLoses() {
        changeNew(Self.goal, to: 35, at: 100)
        // Changed before, while that iPhone was offline: its whole set, the
        // goal of before included, reaches iCloud after this iPhone's send.
        changeOld(Self.theme, to: "light", at: 60)
        #expect(cloud.object(forKey: Self.goal) as? Int == 20)

        #expect(syncNew(at: 110) == .pushed)
        #expect(new.object(forKey: Self.goal) as? Int == 35)
        #expect(cloud.object(forKey: Self.goal) as? Int == 35)

        // The old iPhone reads the newer set whole, as between two of its kind.
        #expect(syncOld() == .pulled)
        #expect(old.object(forKey: Self.goal) as? Int == 35)
        #expect(old.object(forKey: Self.theme) as? String == "dark")
        #expect(syncNew(at: 120) == .unchanged)
    }

    @Test("Nothing of a late whole set is read while this iPhone may not send yet")
    func lateWholeSetWaitsForTheOnboarding() {
        changeNew(Self.goal, to: 35, at: 100)
        changeOld(Self.theme, to: "light", at: 60)

        let outcome = CloudFieldSync.reconcile(fields, local: new, cloud: cloud, resolved: resolved, sendingAt: nil)

        #expect(outcome == .unchanged)
        #expect(new.object(forKey: Self.goal) as? Int == 35)
        #expect(new.object(forKey: Self.theme) as? String == "dark")
        #expect(cloud.object(forKey: Self.goal) as? Int == 20)
    }

    @Test("« Réinitialiser » done on v1.74.1 reaches this build")
    func resetOfOldReachesNew() {
        changeNew(Self.goal, to: 35, at: 100)
        #expect(syncOld() == .pulled)

        SyncOf1741.reset(Self.keys, local: old, cloud: cloud, now: Date(timeIntervalSince1970: 200))

        #expect(syncNew(at: 210) == .pulled)
        for key in Self.keys { #expect(new.object(forKey: key) == nil) }
        #expect(new.object(forKey: stamp) as? Double == 200)
        // Read once: what is chosen afterwards stays.
        changeNew(Self.goal, to: 40, at: 220)
        #expect(syncNew(at: 230) == .unchanged)
        #expect(new.object(forKey: Self.goal) as? Int == 40)
        #expect(syncOld() == .pulled)
        #expect(old.object(forKey: Self.goal) as? Int == 40)
    }

    @Test("A setting changed here and not sent yet survives the reset of v1.74.1, and is sent after it")
    func waitingChangeSurvivesTheReset() {
        new.set(45, forKey: Self.goal)
        CloudFieldSync.markChanged([Self.goal], in: new)
        SyncOf1741.reset(Self.keys, local: old, cloud: cloud, now: Date(timeIntervalSince1970: 200))

        #expect(syncNew(at: 210) == .pulled)
        #expect(new.object(forKey: Self.goal) as? Int == 45)
        #expect(new.object(forKey: Self.theme) == nil)
        #expect(cloud.object(forKey: Self.goal) as? Int == 45)
    }

    @Test("« Réinitialiser » done on this build reaches the iPhone on v1.74.1")
    func resetOfNewReachesOld() {
        changeOld(Self.goal, to: 35, at: 100)
        #expect(syncNew(at: 110) == .pulled)
        let newInstall: [String: Any] = [Self.goal: 20, Self.theme: "system", Self.slot: false]

        CloudFieldSync.reset(fields, local: new, cloud: cloud, resolved: newInstall, now: Date(timeIntervalSince1970: 200))

        #expect(syncOld() == .pulled)
        #expect(old.object(forKey: Self.goal) as? Int == 20)
        #expect(old.object(forKey: Self.theme) as? String == "system")
        #expect(old.object(forKey: Self.slot) as? Bool == false)
    }

    @Test("Two iPhones on this build still merge key by key when the older stamp reaches iCloud last")
    func newBuildsMergeOutOfOrder() {
        changeNew(Self.goal, to: 35, at: 100)
        // The other iPhone on this build changed its theme at 90, without
        // having seen the send of 100, and its send arrives after it.
        cloud.set("light", forKey: Self.theme)
        cloud.set(90.0, forKey: stamp)
        cloud.set(90.0, forKey: "preferences.fieldsSentAt")

        #expect(syncNew(at: 110) == .pulled)
        #expect(new.object(forKey: Self.theme) as? String == "light")
        #expect(new.object(forKey: Self.goal) as? Int == 35)
        #expect(cloud.object(forKey: Self.goal) as? Int == 35)
    }
}
