import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// What the watch counted beyond Santé (#881): a strength session's sets,
/// exercise by exercise, and an interval plan's steps.
///
/// Shown only when the watch sent them: a session from another app, or
/// recorded before #881, has nothing here.
struct WorkoutDetailSets: View {
    let details: [SessionDetail]

    /// The details of `summary`'s legs, from the iPhone's own store.
    init(summary: WorkoutSummary) {
        let legs = summary.legs.isEmpty ? [summary.outing].compactMap(\.self) : summary.legs.compactMap(\.outing)
        details = SessionDetailStore.details(of: legs)
    }

    var body: some View {
        ForEach(Array(details.enumerated()), id: \.offset) { _, detail in
            if let strength = detail.strength, !strength.sets.isEmpty {
                section("SÉRIES") {
                    ForEach(Array(strength.blocks.enumerated()), id: \.offset) { _, block in
                        row(
                            title: block.exercise.map(detail.exerciseName) ?? String(localized: "Exercice libre"),
                            value: block.text(),
                            spoken: block.spokenText(),
                            caption: String(localized: "\(block.sets.count) séries")
                        )
                    }
                }
            }
            if let steps = detail.intervals, !steps.isEmpty {
                section("INTERVALLES") {
                    ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                        row(
                            title: [step.kind.label, step.repetition.map(String.init)].compactMap(\.self).joined(separator: " "),
                            value: shortDurationText(seconds: step.duration),
                            spoken: spokenDurationText(seconds: step.duration),
                            caption: step.distanceMeters.map { IntervalPlan.Goal.distance(meters: $0).label() }
                        )
                    }
                }
            }
        }
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(1)
            VStack(spacing: 10) {
                rows()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fouleeGlass(cornerRadius: 22)
    }

    private func row(title: String, value: String, spoken: String, caption: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(FouleeFont.body.weight(.semibold))
                if let caption {
                    Text(caption)
                        .font(FouleeFont.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(value)
                .font(FouleeFont.body)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text([title, caption].compactMap(\.self).joined(separator: ", ")))
        .accessibilityValue(Text(spoken))
    }
}
