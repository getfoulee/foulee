import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Tes séances » (#1215, #1416): every outing of the period under the
/// chart and its totals, the newest on top, each opening its detail. The
/// outings of the day picked on the chart stand out, and the list scrolls to
/// them.
struct RecapPeriodOutings: View {
    let outings: PeriodOutings
    /// Each outing's figures, worked out with the period (#1340).
    let headlines: [WorkoutSummary.ID: [SessionFigure]]
    let recap: Recap
    let selectedDay: Date?

    @State private var showsAll = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A month shows its five newest outings first.
    private static let monthLimit = 5

    private var isWeek: Bool { recap.period.kind == .week }

    private var shownDays: [OutingDay] {
        isWeek || showsAll ? outings.days : outings.prefix(Self.monthLimit)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tes séances")
                .font(FouleeFont.title2)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 4)
            ForEach(shownDays) { day in
                let isSelected = selectedDay.map { Calendar.current.isDate($0, inSameDayAs: day.day) } ?? false
                VStack(spacing: 4) {
                    ForEach(day.workouts) { workout in
                        NavigationLink(value: workout) {
                            RecapOutingRow(workout: workout, headline: headlines[workout.id] ?? [])
                        }
                        .buttonStyle(.pressable)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .background {
                    RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous)
                        .fill(isSelected ? FouleeColor.accentMid.opacity(0.1) : .clear)
                }
                .id(day.day)
            }
            if !isWeek, !showsAll, outings.count > Self.monthLimit {
                Button("Voir les \(outings.count) séances") {
                    withAnimation(reduceMotion ? nil : .snappy) { showsAll = true }
                }
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(FouleeColor.accentText)
                .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One outing of the Bilan (#1416): its sport's glyph on its colour, its name
/// and when it began, its first figure (#905) and its duration, and its
/// portions as a bar when it changed sport (#1215).
///
/// The name and the moment wrap rather than being cut; at the accessibility
/// text sizes the figures go under them, so each keeps the row's width.
struct RecapOutingRow: View {
    let workout: WorkoutSummary
    /// Its figures with the sets the watch sent, read by the store (#1340).
    let headline: [SessionFigure]

    @Dependency(\.date) private var date
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let tint = workout.activity.tint
        let isStacked = dynamicTypeSize.isAccessibilitySize
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous)
                .fill(tint.opacity(0.18))
                .frame(width: 50, height: 50)
                .overlay {
                    Image(systemName: workout.activityIcon)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(workout.activityLabel)
                    .font(FouleeFont.headline)
                    .foregroundStyle(FouleeColor.ink)
                Text(moment)
                    .font(FouleeFont.subheadline)
                    .foregroundStyle(FouleeColor.secondaryText)
                if isStacked { figures(alignment: .leading) }
                if workout.legs.count > 1 {
                    OutingLegsBar(workout: workout)
                        .padding(.top, 2)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if !isStacked { figures(alignment: .trailing) }
            Image(systemName: FouleeIcon.chevron)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(FouleeColor.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// The first figure over the duration. Beside the name they hold on one
    /// line each and are never squeezed; under it they wrap like the name.
    private func figures(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            if let figure = headline.first {
                Text(figure.text)
                    .tabularFont(.headline, weight: .bold)
                    .foregroundStyle(FouleeColor.ink)
                    .accessibilityLabel(figure.spokenValue)
            }
            Text(durationText(minutes: Int(workout.durationSeconds / 60)))
                .tabularFont(.subheadline)
                .foregroundStyle(FouleeColor.secondaryText)
                .accessibilityLabel(spokenDurationText(seconds: workout.durationSeconds))
        }
        .lineLimit(alignment == .trailing ? 1 : nil)
        .fixedSize(horizontal: alignment == .trailing, vertical: false)
    }

    /// « Ce matin · 09:41 », « Lundi · 18:30 »: when it began (#1208).
    private var moment: String {
        [OutingMoment.text(of: workout.startedAt, now: date.now), workout.startedAt.clockText]
            .joined(separator: " · ")
    }
}
