import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The streak at the head of the Bilan (issues #445, #1416): « Jours
/// d'affilée », the days in a row and the record, laid over the illustration
/// of the period's newest outing — Encre for a period without one.
///
/// With `isYearShown`, a tap anywhere on it, or on its round button, opens the
/// year below (#1316): those figures are about the streak, not the period, so
/// they wait for the asking. The button keeps 44 pt for a finger (#1396).
struct RecapStreakBanner: View {
    let streak: StreakSummary
    /// The sport whose illustration stands behind, `nil` for Encre.
    var sport: SportID?
    var isYearShown: Binding<Bool>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        backdrop
            .overlay(alignment: .topTrailing) {
                if let isYearShown { yearToggle(isYearShown) }
            }
            .contentShape(.rect)
            .onTapGesture { toggle() }
    }

    @ViewBuilder private var backdrop: some View {
        if let sport {
            SportPanorama(sport) { figures }
        } else {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                    .aspectRatio(SportPanorama<EmptyView>.aspectRatio, contentMode: .fit)
                figures
                    .foregroundStyle(.white)
                    .padding(16)
            }
            .background(
                FouleeColor.inkSurface,
                in: RoundedRectangle(cornerRadius: SportPanorama<EmptyView>.cornerRadius, style: .continuous)
            )
        }
    }

    private var figures: some View {
        VStack(alignment: .leading, spacing: 2) {
            // The words wrap at the larger text sizes rather than being cut
            // (#1444); the banner grows with them.
            Label("Jours d'affilée", systemImage: FouleeIcon.flame)
                .font(FouleeFont.headline)
                .foregroundStyle(FouleeColor.highlight)
                .fixedSize(horizontal: false, vertical: true)
                // Clear of the round button, which stands in the same corner.
                .padding(.trailing, isYearShown == nil ? 0 : 52)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    // The days before the streak began are hidden (#1055).
                    if streak.currentIsAtLeast {
                        Text("au moins")
                            .font(FouleeFont.title3)
                    }
                    Text("\(streak.current)")
                        .scaledNumericFont(size: 58)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityLabel(Text("\(streak.current) jours"))
                }
                Text(recordTitle)
                    .font(FouleeFont.subheadline.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func toggle() {
        guard let isYearShown else { return }
        withAnimation(reduceMotion ? nil : .snappy) { isYearShown.wrappedValue.toggle() }
    }

    /// The round button that says the banner opens, and what VoiceOver
    /// reaches: 44 × 44 pt in the illustration's sky.
    private func yearToggle(_ isShown: Binding<Bool>) -> some View {
        Button(action: toggle) {
            Image(systemName: FouleeIcon.chevron)
                .font(.system(size: 15, weight: .bold))
                .rotationEffect(.degrees(isShown.wrappedValue ? -90 : 90))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(FouleeColor.panoramaShade.opacity(0.55), in: Circle())
        }
        .buttonStyle(.pressable)
        .padding(8)
        .accessibilityLabel(Text(isShown.wrappedValue ? "Masquer tes 12 mois" : "Voir tes 12 mois"))
        .accessibilityHint(Text("Tes totaux de l'année et tes jours les plus réguliers."))
    }

    private var recordTitle: LocalizedStringResource {
        if streak.best == 0 { return "Commence tes jours d'affilée 🔥" }
        // Santé hides the older days: the record is only the best it shares.
        if streak.isHistoryLimited { return "Record d'au moins \(streak.best) jours" }
        guard streak.daysToRecord != nil else { return "🔥 Nouveau record !" }
        return "Record : \(streak.best) jours"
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
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}
