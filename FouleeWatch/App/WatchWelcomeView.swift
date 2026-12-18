import FouleeDesignSystem
import FouleeDomain
import FouleeHealth
import HealthKit
import SwiftUI

/// What the watch app says the first time it opens (#926), before Santé asks
/// for anything: what it records, and that the iPhone follows. One tap, then
/// the home screen loads and Santé's sheet comes up, then Position and
/// Mouvements (#1332).
struct WatchWelcomeView: View {
    var onContinue: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: FouleeIcon.sparkle)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color("AccentColor"))
                    .accessibilityHidden(true)
                Text("Foulée")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("Démarre tes séances au poignet : course, vélo, renfo, intervalles…")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                Text("Ton iPhone les suit, et chaque sport compte pour tes jours d'affilée.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                // The voice is off until the iPhone turns it on (#1332): say
                // where, rather than leave the wrist silent with no reason.
                Text("Annonces vocales et favoris : dans Foulée sur ton iPhone.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                // In the scroll, under the text, rather than pinned over it
                // (#951): the pinned capsule covered the end of the sentence on
                // a 46 mm watch. Nothing else to do here, so reaching the button
                // after the last word costs nothing, at any text size.
                Button(action: onContinue) {
                    Text("Continuer")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color("AccentColor"))
                .padding(.top, 4)
            }
            .padding(.horizontal, 8)
        }
    }
}

/// Whether the watch greets its wearer before the home screen (#926).
nonisolated enum WatchWelcome {
    static let key = "watch.welcomeSeen"

    /// Once, on a new install: an install that already answered Santé's
    /// question for the water it logs has used the watch before.
    ///
    /// The flag first (#1356): Santé is asked only when the welcome was never
    /// seen, since its answer costs a round trip that can freeze the watch.
    static func isNeeded(
        defaults: UserDefaults = .standard,
        askHealth: () async -> Bool = healthAnswered
    ) async -> Bool {
        if let known = known(defaults: defaults) { return known }
        return !(await askHealth())
    }

    /// What the flag alone settles: `false` once the welcome was seen, `nil`
    /// when only Santé can tell.
    static func known(defaults: UserDefaults = .standard) -> Bool? {
        defaults.bool(forKey: key) ? false : nil
    }

    static func markSeen(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key)
    }

    /// Whether Santé already asked this watch for the water it logs, the
    /// first thing the home screen asks. Off the main actor (#1356).
    static func healthAnswered() async -> Bool {
        await WaterLog.writeStatus(store: HKHealthStore()) != .notDetermined
    }
}
