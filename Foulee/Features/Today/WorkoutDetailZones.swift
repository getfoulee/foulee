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
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            .frame(width: 84, alignment: .leading)
            // The watch's colours (#1178, #1213): the same zone, the same colour.
            ProgressCapsule(progress: zones.share(of: zone), fill: HeartRateZonePalette.color(of: zone.number))
                .frame(height: 8)
            Text(verbatim: shortDurationText(seconds: zone.seconds))
                .font(FouleeFont.caption.monospacedDigit())
                .foregroundStyle(FouleeColor.secondaryText)
                .frame(minWidth: 44, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: zone.spokenText()))
    }
}
