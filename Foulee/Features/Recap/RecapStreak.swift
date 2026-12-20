import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The streak at the head of the Bilan (issue #445): the flame, the days in a
/// row, and how far the record is.
///
/// With `isYearShown`, a tap anywhere on it, or on its « Voir tes 12 mois » row,
/// opens the year below (#1316): those figures are about the streak, not the
/// period, so they wait for the asking.
struct RecapStreakHeader: View {
    let streak: StreakSummary
    var isYearShown: Binding<Bool>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The flame above the text at the accessibility sizes: beside it,
            // « JOURS D'AFFILÉE » broke mid-word (issue #658).
            AdaptiveStack(stacked: VStackLayout(alignment: .leading, spacing: 14), regular: HStackLayout(spacing: 14)) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(FouleeColor.streakGradient)
                    .frame(width: 56, height: 56)
                    .overlay {
                        Image(systemName: FouleeIcon.flame)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .shadow(color: FouleeColor.streakGlow.opacity(0.35), radius: 14, y: 6)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Jours d'affilée")
                        .textCase(.uppercase)
                        .font(FouleeFont.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .tracking(1)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        // The days before the streak began are hidden (#1055).
                        if streak.currentIsAtLeast {
                            Text("au moins")
                                .font(FouleeFont.title3)
                                .foregroundStyle(.secondary)
                        }
                        Text("\(streak.current)")
                            .scaledNumericFont(size: 36)
                        Text(streak.current == 1 ? "jour" : "jours")
                            .font(FouleeFont.title3)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(recordTitle)
                        .font(FouleeFont.headline)
                    Spacer()
                    if streak.best > 0 {
                        Text("\(streak.current) / \(streak.best)")
                            .scaledNumericFont(size: 15, weight: .semibold)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(
                                streak.isHistoryLimited
                                    ? Text("Record d'au moins \(streak.best) jours")
                                    : Text("Record : \(streak.best) jours")
                            )
                    }
                }
                ProgressCapsule(progress: streak.recordProgress, fill: FouleeColor.streakGradient)
                    .frame(height: 8)
            }
            if let isYearShown { yearToggle(isYearShown) }
        }
        .padding(18)
        .contentShape(.rect)
        .onTapGesture { toggle() }
        .fouleeGlass(cornerRadius: 22)
    }

    private func toggle() {
        guard let isYearShown else { return }
        withAnimation(reduceMotion ? nil : .snappy) { isYearShown.wrappedValue.toggle() }
    }

    /// The row that says the header opens, and what VoiceOver reaches.
    private func yearToggle(_ isShown: Binding<Bool>) -> some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Text(isShown.wrappedValue ? "Masquer tes 12 mois" : "Voir tes 12 mois")
                    .contentTransition(.opacity)
                Spacer(minLength: 0)
                Image(systemName: FouleeIcon.chevron)
                    .rotationEffect(.degrees(isShown.wrappedValue ? -90 : 90))
                    .accessibilityHidden(true)
            }
            .font(FouleeFont.footnote.weight(.semibold))
            .foregroundStyle(ReadablePalette.purpleText)
            .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .accessibilityHint(Text("Tes totaux de l'année et tes jours les plus réguliers."))
    }

    private var recordTitle: LocalizedStringResource {
        if streak.best == 0 { return "Démarre ta suite de jours 🔥" }
        // Santé hides the older days: the record is only the best it shares.
        if streak.isHistoryLimited { return "Record sur l'historique partagé" }
        guard let remaining = streak.daysToRecord else { return "🔥 Nouveau record !" }
        return "Plus que \(remaining) jours pour ton record"
    }
}

/// The year under the streak, once its header is touched (issues #445,
/// #1316): its totals, and the weekdays kept best. The same whatever the
/// period on screen.
struct RecapYear: View {
    let streak: StreakSummary

    var body: some View {
        GlassSection("Sur 12 mois") {
            FigureRow {
                total(value: "\(streak.walks)", label: streak.walks == 1 ? "objectif tenu" : "objectifs tenus")
                total(value: durationText(minutes: streak.minutes), label: "d'activité")
                total(value: streak.rate.percentText(), label: "réussite")
            }
        }
        GlassSection("Tes jours les plus réguliers") {
            StreakWeekdayBreakdown(stats: streak.weekdays)
        }
    }

    private func total(value: String, label: LocalizedStringResource) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .scaledNumericFont(size: 20, weight: .semibold)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(label)
                .font(FouleeFont.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}
