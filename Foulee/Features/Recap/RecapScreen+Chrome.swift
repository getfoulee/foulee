import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The period's name between a chevron back and a chevron forward (issues
/// #444, #1416). The swipe does the same; the chevrons are what VoiceOver
/// reads, and what says there is somewhere to go. A `nil` action greys its
/// chevron out.
struct RecapPeriodNavigator: View {
    let title: String
    let earlier: (() -> Void)?
    let later: (() -> Void)?

    var body: some View {
        HStack {
            chevron(FouleeIcon.back, label: "Période précédente", action: earlier)
            Spacer(minLength: 0)
            Text(title)
                .font(FouleeFont.title3.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.opacity)
            Spacer(minLength: 0)
            chevron(FouleeIcon.chevron, label: "Période suivante", action: later)
        }
    }

    private func chevron(_ icon: String, label: LocalizedStringResource, action: (() -> Void)?) -> some View {
        RoundActionButton(label: label, systemImage: icon) { action?() }
            .disabled(action == nil)
    }
}

/// The headline, days and totals of a period still being read, redacted: the
/// page keeps its shape until the figures arrive (#1318).
struct RecapSkeleton: View {
    let recap: Recap

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RecapPeriodHeadline(recap: recap, isRevealed: false)
            RecapDaysView(recap: recap, selection: .constant(nil), isRevealed: false)
            Divider()
            RecapPeriodTotals(totals: recap.totals)
        }
        .redacted(reason: .placeholder)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lecture de ton bilan…")
    }
}
