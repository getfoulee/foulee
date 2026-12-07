import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The muscle groups the period's strength sets worked (#885): the sets of
/// each, from what the watch sent. Absent without a set.
struct RecapMuscles: View {
    let groups: [(group: StrengthMuscleGroup, sets: Int)]

    init(period: DateInterval) {
        groups = StrengthProgress.setsByMuscle(in: SessionDetailStore.all(), during: period)
    }

    var body: some View {
        if let most = groups.first?.sets, most > 0 {
            GlassSection("Muscles travaillés") {
                VStack(spacing: 10) {
                    ForEach(groups, id: \.group) { item in
                        row(item.group, sets: item.sets, share: Double(item.sets) / Double(most))
                    }
                }
            }
        }
    }

    private func row(_ group: StrengthMuscleGroup, sets: Int, share: Double) -> some View {
        HStack(spacing: 12) {
            Text(group.label)
                .font(FouleeFont.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            GeometryReader { proxy in
                Capsule()
                    .fill(ActivityPalette.training.gradient)
                    .frame(width: max(8, proxy.size.width * share))
            }
            .frame(height: 8)
            .frame(maxWidth: .infinity)
            Text("\(sets)")
                .font(FouleeFont.body.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(group.label))
        .accessibilityValue(Text("\(sets) séries"))
    }
}
