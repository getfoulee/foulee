import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The streak, as a flame and « 34 j » in a Piste capsule beside
/// « Aujourd'hui » (#1413).
///
/// It had a whole card to itself, beside the weather. The number is the part
/// read every day; the record and the year are one tap away, at the head of
/// the Bilan on the month in progress (issue #445).
///
/// The capsule came back once the settings moved up to the date's line: the
/// title now has the row to share with the badge alone.
struct TodayStreakBadge: View {
    var streak: Int
    var bestStreak: Int
    /// « 30+ » when Santé hides the days before the streak began (#1055).
    var limit = StreakLimit.none
    /// Frozen by a pause (#753): the pause's glyph instead of the flame.
    var isPaused = false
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
            HStack(spacing: 6) {
                Image(systemName: isPaused ? FouleeIcon.pause : FouleeIcon.flame)
                    .scaledSystemFont(size: 18, weight: .semibold)
                // « 34 j », the glossary's badge and the widgets' own text: a
                // bare number did not say it counts days.
                Text(verbatim: StreakText.days(streak, isAtLeast: limit.isAtLeast))
                    .scaledNumericFont(size: 20, weight: .bold)
            }
            // The minutes' text shade on Piste's tint: 4.5:1 in light mode.
            .foregroundStyle(FouleeColor.minutesText)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(FouleeColor.action.opacity(0.16), in: Capsule())
        }
        .buttonStyle(.pressable)
        // No `.accessibilityElement(children: .ignore)`: on a `Button` it swaps
        // the button's own element for a plain one, and VoiceOver — like the
        // App Store capture querying `buttons` — no longer finds a button.
        .accessibilityLabel("Jours d'affilée")
        .accessibilityValue(isPaused ? Text("\(Text(spokenValue)), en pause") : Text(spokenValue))
        .accessibilityHint("Ouvre le Bilan du mois")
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
