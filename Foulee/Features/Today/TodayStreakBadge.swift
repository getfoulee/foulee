import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The streak, as a flame and « 34 j » beside the profile button.
///
/// It had a whole card to itself, beside the weather. The number is the part
/// read every day; the record and the year are one tap away, at the head of
/// the Bilan on the month in progress (issue #445).
///
/// **No capsule behind it.** With one, the badge was wide enough on an iPhone
/// SE to push « Aujourd'hui » onto two lines.
struct TodayStreakBadge: View {
    var streak: Int
    var bestStreak: Int
    /// « 30+ » when Santé hides the days before the streak began (#1055).
    var limit = StreakLimit.none
    var onTap: () -> Void

    /// Hidden at 0 (#1309): a bare « 0 » beside a flame greeted every new
    /// user and said nothing they could act on.
    var body: some View {
        if streak > 0 {
            badge
        }
    }

    private var badge: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: FouleeIcon.flame)
                    .scaledSystemFont(size: 20, weight: .semibold)
                    .foregroundStyle(FouleeColor.warning)
                // « 34 j », the glossary's badge and the widgets' own text: a
                // bare number did not say it counts days.
                Text(verbatim: StreakText.days(streak, isAtLeast: limit.isAtLeast))
                    .scaledNumericFont(size: 22, weight: .semibold)
            }
        }
        .buttonStyle(.pressable)
        // No `.accessibilityElement(children: .ignore)`: on a `Button` it swaps
        // the button's own element for a plain one, and VoiceOver — like the
        // App Store capture querying `buttons` — no longer finds a button.
        .accessibilityLabel("Jours d'affilée")
        .accessibilityValue(spokenValue)
        .accessibilityHint("Ouvre le bilan du mois")
        // Same handle the old streak card carried: the App Store capture
        // (issue #235) waits on it as the home's sentinel, then taps it.
        .accessibilityIdentifier(TodayAccessibility.streakCard)
    }

    private var spokenValue: LocalizedStringResource {
        switch limit {
        case .none: "\(streak) jours, record \(bestStreak) jours"
        case .recordOnly: "\(streak) jours, record d'au moins \(bestStreak) jours"
        case .streakAndRecord: "Au moins \(streak) jours, record d'au moins \(bestStreak) jours"
        }
    }
}
