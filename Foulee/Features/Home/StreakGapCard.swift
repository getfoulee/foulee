import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Tu étais en pause ? » (#753): asked once on the home when the streak has
/// just broken, for whoever fell ill without telling the app.
struct StreakGapCard: View {
    let gap: StreakGap
    let preferences: UserPreferences

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Tu étais en pause ?")
                    .font(FouleeFont.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Si oui, tu retrouves tes \(gap.mended) jours d'affilée.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 12) {
                Button { preferences.streakPauses.append(gap.pause) } label: {
                    ActionPillLabel(title: "Oui", style: .primary, size: .compact)
                }
                Button { preferences.streakGapAnswered = gap.pause.lastDay } label: {
                    ActionPillLabel(title: "Non", style: .secondary, size: .compact)
                }
            }
            .buttonStyle(.pressable)
        }
        .foregroundStyle(FouleeColor.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .fouleeGlass(cornerRadius: FouleeRadius.inner)
    }
}

extension View {
    /// Keeps the pauses as Santé's days leave them: a goal reached ends the
    /// one under way, and what it became is stored, so a goal lowered later
    /// does not end it sooner.
    func settlesPauses(of store: TodayStore, in preferences: UserPreferences) -> some View {
        onChange(of: store.settledPauses, initial: true) { _, settled in
            guard let settled, store.inputs.pauses == preferences.streakPauses, settled != preferences.streakPauses else { return }
            preferences.streakPauses = settled
        }
    }
}
