import FouleeDesignSystem
import FouleeDomain
import HealthKit
import SwiftUI

/// What the watch app says the first time it opens (#926), before Santé asks
/// for anything: what it records, and that the iPhone follows. One tap, then
/// the home screen loads and Santé's sheet comes up.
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
                Text("Ton iPhone les suit, et chaque sport compte pour ta série.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 8)
        }
        .pinnedAction {
            Button(action: onContinue) {
                Text("Continuer")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color("AccentColor"))
        }
    }
}

/// Whether the watch greets its wearer before the home screen (#926).
nonisolated enum WatchWelcome {
    static let key = "watch.welcomeSeen"

    /// Once, on a new install: an install that already answered Santé's
    /// question for the water it logs has used the watch before.
    static func isNeeded(defaults: UserDefaults = .standard, healthAnswered: Bool) -> Bool {
        !defaults.bool(forKey: key) && !healthAnswered
    }

    static func markSeen(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key)
    }

    /// Whether Santé already asked this watch for the water it logs, the
    /// first thing the home screen asks.
    static var healthAnswered: Bool {
        HKHealthStore().authorizationStatus(for: HKQuantityType(.dietaryWater)) != .notDetermined
    }
}
