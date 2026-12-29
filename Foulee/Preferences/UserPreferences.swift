import Dependencies
import FouleeDomain
import Foundation
import Observation
import WidgetKit

/// Single source of truth for user-tunable settings, for the screens. Reads
/// `UserDefaults` once and writes it synchronously on every change, so
/// SwiftUI stays in sync without an explicit save call.
///
/// The settings themselves are `PreferencesSnapshot`'s: each is read here by
/// its name (`preferences.minutesGoal`), observed on its own, and stored as
/// its row of `PreferencesSnapshot.fields` says. A background wake reads the
/// same snapshot, without this object.
///
/// Initialiser takes an injectable `UserDefaults` so previews and tests
/// can use a clean suite without polluting the real defaults database.
///
/// With a `cloud` store, every setting iCloud carries follows the user's
/// other iPhones (issue #616), one setting at a time: see `CloudFieldSync`.
@Observable
@dynamicMemberLookup
final class UserPreferences {
    /// How long a setting must stay unchanged before it goes to iCloud: a
    /// slider's steps go as one.
    static let cloudDelay: Duration = .seconds(1)

    @ObservationIgnored
    private var values: PreferencesSnapshot

    /// The sport of the latest outing started on this iPhone, or on the watch
    /// from here (#743): what « Démarrer » starts again. This iPhone's alone,
    /// never synced: a start is not a setting.
    var lastSport: LastSport? {
        didSet {
            guard let lastSport, lastSport != oldValue else { return }
            LastSportPreference.write(lastSport, to: defaults)
        }
    }

    /// « Masquer les chiffres » (#717): the widgets and the Live Activity hide
    /// their figures while the iPhone is locked. Off unless turned on. In the
    /// app group, where the widgets read it, and never synced: a Lock Screen
    /// is this iPhone's. See `LockScreenPrivacy`.
    var hidesFiguresWhenLocked: Bool {
        didSet {
            guard hidesFiguresWhenLocked != oldValue else { return }
            LockScreenPrivacy.write(hidesFiguresWhenLocked, to: appGroup)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    @ObservationIgnored
    /// Read by the reminder schedulers for what this device has seen
    /// (`NotificationPromptGate`).
    let defaults: UserDefaults
    @ObservationIgnored
    private let cloud: SettingsKeyValueStore?
    /// Where the settings the widgets read are kept: the app group in the
    /// app, `defaults` in a test or a preview.
    @ObservationIgnored
    private let appGroup: UserDefaults
    /// The wait before the settings changed here go to iCloud.
    @ObservationIgnored
    private var cloudTask: Task<Void, Never>?
    @ObservationIgnored
    @Dependency(\.date) private var date
    @ObservationIgnored
    @Dependency(\.continuousClock) private var clock
    @ObservationIgnored
    @Dependency(\.outingMerges) private var outingMerges

    /// Reads the settings. The one thing written is the favourite sports of
    /// an install from before them (`FavoriteSportsPreference.migrate`): a
    /// change of layout, the same on every iPhone. No default is written.
    init(defaults: UserDefaults = .standard, cloud: SettingsKeyValueStore? = nil, appGroup: UserDefaults? = nil) {
        self.defaults = defaults
        self.cloud = cloud
        self.appGroup = appGroup ?? defaults
        self.hidesFiguresWhenLocked = LockScreenPrivacy.hidesFigures(in: appGroup ?? defaults)
        FavoriteSportsPreference.migrate(defaults)
        self.values = PreferencesSnapshot(defaults: defaults)
        self.lastSport = LastSportPreference.read(from: defaults)
    }

    /// A setting, by its name in `PreferencesSnapshot`. Setting it to the
    /// value it has still stores it, as it always did: the onboarding leaves
    /// an accepted default on disk that way (#219). It tells no view and
    /// sends nothing to iCloud.
    subscript<Value: Equatable>(dynamicMember keyPath: WritableKeyPath<PreferencesSnapshot, Value>) -> Value {
        get {
            access(keyPath: \.[dynamicMember: keyPath])
            return values[keyPath: keyPath]
        }
        set {
            guard let field = PreferencesSnapshot.fields.first(where: { $0.keyPath == keyPath }) else { return }
            let changed = newValue != values[keyPath: keyPath]
            if changed { mutate([field]) { values[keyPath: keyPath] = newValue } }
            field.write(values, defaults)
            if changed { didChange(field) }
        }
    }

    /// Every setting at once: what a consumer's inputs are made of
    /// (`TodayInputs`, the reminders' plans). Reading it follows every setting.
    var snapshot: PreferencesSnapshot {
        access(keyPath: \.snapshot)
        return values
    }
}

extension UserPreferences {
    /// The favourite sports as the walk / run / both choice the onboarding and
    /// Settings offer.
    var activityMode: ActivityMode {
        get { ActivityMode(favorites: self.favoriteSports) }
        set { self.favoriteSports = newValue.favoriteSports }
    }

    /// The outing's time slot, `nil` when there is none (#929).
    var timeSlot: ClosedRange<TimeOfDay>? { snapshot.timeSlot }

    /// Remembers `activity` as the sport « Démarrer » starts next (#743).
    func recordStart(of activity: SessionActivity) {
        lastSport = LastSport(activity, at: date.now)
    }

    /// Picks up the last sport the watch sent, which `PhoneWatchSync` kept in
    /// the defaults when it was the newer (#830).
    func reloadLastSport() {
        lastSport = LastSportPreference.newest(lastSport, in: defaults)
    }

    /// Brings in what another iPhone changed, then sends what changed here:
    /// at launch, each time iCloud reports a change, when the app leaves the
    /// screen, and `cloudDelay` after a setting changed. Nothing is sent
    /// before the onboarding is over.
    func syncWithCloud() {
        cloudTask?.cancel()
        cloudTask = nil
        if values.hasCompletedOnboarding { storeInstallationDefaults() }
        guard let cloud else { return }
        let outcome = CloudFieldSync.reconcile(
            PreferencesSnapshot.cloudFields,
            local: defaults,
            cloud: cloud,
            resolved: values.cloudValues(keeping: defaults),
            sendingAt: values.hasCompletedOnboarding ? date.now : nil
        )
        if outcome == .pulled { reload() }
    }

    /// Réglages › À propos › Réinitialiser (issue #618): every setting back to a
    /// new install's and every outing merge undone, on this iPhone and,
    /// through iCloud, on the others; then the onboarding again, on this
    /// iPhone only. Nothing in Santé is touched.
    func reset() {
        cloudTask?.cancel()
        cloudTask = nil
        let synced = PreferencesSnapshot.cloudFields
        if let cloud {
            let newInstall = PreferencesSnapshot().cloudValues()
            CloudFieldSync.reset(synced, local: defaults, cloud: cloud, resolved: newInstall, now: date.now)
        } else {
            for field in synced { defaults.removeObject(forKey: field.key) }
        }
        outingMerges.write([])
        hidesFiguresWhenLocked = false
        RunningSensorStore.write(nil, to: defaults)
        // Before the reload: a new install's defaults, hydration on included.
        defaults.removeObject(forKey: PreferenceKeys.hasCompletedOnboarding)
        reload()
    }

    /// Runs `change` as a mutation of each of `fields`, and of the whole.
    private func mutate(_ fields: ArraySlice<PreferenceField>, _ change: () -> Void) {
        guard let field = fields.first else { return withMutation(keyPath: \.snapshot, change) }
        field.notify(self) { mutate(fields.dropFirst(), change) }
    }

    private func didChange(_ field: PreferenceField) {
        if field.key == PreferenceKeys.hasCompletedOnboarding, values.hasCompletedOnboarding {
            // What the onboarding chose goes to iCloud now that it may.
            storeInstallationDefaults()
            if cloud != nil { scheduleCloudSync() }
        }
        guard cloud != nil, !field.cloud.isEmpty else { return }
        CloudFieldSync.markChanged(field.cloud.map(\.key), in: defaults)
        scheduleCloudSync()
    }

    private func scheduleCloudSync() {
        cloudTask?.cancel()
        cloudTask = Task { [weak self, clock] in
            try? await clock.sleep(for: Self.cloudDelay)
            guard !Task.isCancelled else { return }
            self?.syncWithCloud()
        }
    }

    /// Writes the settings whose default depends on the installation
    /// (hydration, the time slot), once it is set up: from then on the key is
    /// there, and no reader has to tell a new install from an old one.
    private func storeInstallationDefaults() {
        for field in PreferencesSnapshot.fields where field.dependsOnInstallation {
            guard defaults.object(forKey: field.key) == nil else { continue }
            field.write(values, defaults)
        }
    }

    /// Reads every setting back from the defaults, after iCloud brought a
    /// change or a reset: no row of the table can be left out.
    private func reload() {
        FavoriteSportsPreference.migrate(defaults)
        let fresh = PreferencesSnapshot(defaults: defaults)
        let changed = PreferencesSnapshot.fields.filter { $0.differs(values, fresh) }
        mutate(changed[...]) { values = fresh }
    }
}
