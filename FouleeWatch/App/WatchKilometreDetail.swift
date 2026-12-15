import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The kilometre just run, in place of the session block on « Séance » for
/// 8 s (#1180, maquette `docs/design/seance-montre`, « Kilomètre »): its time,
/// its sport or « Marche et course », and a bar with each sport's share, each
/// at its own pace. The sport above and the heart-rate curve below stay put.
struct WatchKilometreDetail: View {
    let split: KilometreSplit
    let figureSize: CGFloat
    let captionSize: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("Kilomètre \(split.kilometre)")
                .scaledSystemFont(size: captionSize, weight: .semibold)
                .textCase(.uppercase)
                .tracking(0.6)
                .foregroundStyle(MetricPalette.distance)
            HStack(alignment: .firstTextBaseline) {
                Text(split.duration.walkClockText)
                    .scaledNumericFont(size: figureSize, weight: .semibold)
                Spacer(minLength: 4)
                Text(split.activityText)
                    .scaledSystemFont(size: captionSize + 1, weight: .semibold)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            bar
            shares
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(split.announcement)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Touche pour revenir à la séance")
    }

    /// One stretch per sport, in proportion to its distance, 2 pt apart.
    private var bar: some View {
        GeometryReader { geometry in
            let gaps = CGFloat(max(parts.count - 1, 0)) * 2
            let total = max(parts.reduce(0) { $0 + $1.meters }, 1)
            HStack(spacing: 2) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    Capsule()
                        .fill(part.activity.tint)
                        .frame(width: max(0, (geometry.size.width - gaps) * part.meters / total))
                }
            }
        }
        .frame(height: 6)
    }

    /// « 520 m · 5'32" » under the bar, each in its sport's colour: the first
    /// on the left, the last on the right.
    private var shares: some View {
        HStack {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if index > 0 { Spacer(minLength: 4) }
                Text(part.shareText)
                    .foregroundStyle(part.activity.tint)
            }
        }
        .scaledSystemFont(size: captionSize + 1, weight: .semibold)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    /// The kilometre's stretches; one whole bar for a kilometre recorded
    /// before its parts were kept.
    private var parts: [KilometreSplit.Part] {
        if !split.parts.isEmpty { return split.parts }
        return split.activity.map { [KilometreSplit.Part(activity: $0, meters: 1_000, duration: split.duration)] } ?? []
    }
}
