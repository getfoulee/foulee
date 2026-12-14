import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The time in each heart-rate zone, under the curve of the detail (#1056):
/// one row per zone, its range, its share as a capsule and its time.
struct WorkoutDetailZones: View {
    let zones: HeartRateZones

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Temps par zone")
                .font(FouleeFont.footnote.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            ForEach(zones.zones) { zone in
                row(zone)
            }
        }
    }

    private func row(_ zone: HeartRateZones.Zone) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: zone.title())
                    .font(FouleeFont.caption.weight(.semibold))
                Text(verbatim: zone.rangeText())
                    .font(FouleeFont.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 84, alignment: .leading)
            ProgressCapsule(progress: zones.share(of: zone), fill: Self.tint(of: zone, among: zones.zones.count))
                .frame(height: 8)
            Text(verbatim: shortDurationText(seconds: zone.seconds))
                .font(FouleeFont.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 44, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: zone.spokenText()))
    }

    /// The heart rate's red, paler for the easier zones.
    private static func tint(of zone: HeartRateZones.Zone, among count: Int) -> Color {
        MetricPalette.heartRate.opacity(0.35 + 0.65 * Double(zone.number) / Double(max(count, 1)))
    }
}
