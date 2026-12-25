import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Kilomètres » in the detail (#1213, maquette `docs/design/iphone`,
/// « Détail »): each kilometre's number, its bar and its time. The bar is as
/// long as the kilometre was slow, the slowest filling the row, and holds one
/// capsule per sport; a kilometre astride two sports says each part's
/// distance and pace under its bar, and the kilometre started last is grey,
/// with its distance.
///
/// A split is a mile where the region counts in miles (#1672): the title,
/// the numbers and the figures follow `kilometres.units`.
struct WorkoutDetailKilometres: View {
    let kilometres: RouteKilometres

    var body: some View {
        let shares = kilometres.barShares
        return VStack(alignment: .leading, spacing: 14) {
            Text(kilometres.units.distance.splitsTitle())
                .sectionEyebrow()
            ForEach(kilometres.splits) { split in
                row(split, share: shares[split.kilometre] ?? 1)
            }
            if let remainder = kilometres.remainder {
                remainderRow(remainder)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fouleeGlass()
    }

    /// One split's length in metres: a kilometre, or a mile.
    private var length: Double { kilometres.units.distance.meters }

    private func row(_ split: KilometreSplit, share: Double) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(verbatim: "\(split.kilometre)")
                .tabularFont(.callout, weight: .semibold)
                .frame(minWidth: 22, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                bar(split.parts, share: share)
                if split.parts.count > 1 {
                    Text(split.parts.map { "\($0.shareText(in: split.units)) \($0.activity.label.lowercased())" }.joined(separator: " · "))
                        .font(FouleeFont.caption)
                        .foregroundStyle(FouleeColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(split.duration.walkClockText)
                .tabularFont(.callout, weight: .semibold)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(split.title))
        .accessibilityValue(spoken(split))
    }

    /// One capsule per sport, as long as its share of the kilometre, in a
    /// bar that takes `share` of the row (`RouteKilometres.barShares`).
    private func bar(_ parts: [KilometreSplit.Part], share: Double) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width * share - 3 * CGFloat(parts.count - 1)
            HStack(spacing: 3) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    Capsule()
                        .fill(part.activity.tint)
                        .frame(width: max(4, width * part.meters / length))
                }
            }
        }
        .frame(height: 8)
    }

    private func remainderRow(_ remainder: RouteKilometres.Remainder) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: "+")
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(FouleeColor.secondaryText)
                .frame(minWidth: 22, alignment: .leading)
            ProgressCapsule(progress: remainder.meters / length, fill: remainder.activity?.tint ?? ActivityPalette.neutral)
                .frame(height: 8)
            Text(distanceText(km: remainder.meters / 1_000, fractionDigits: 1, units: kilometres.units))
                .tabularFont(.callout)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dernier bout")
        .accessibilityValue(distanceText(km: remainder.meters / 1_000, fractionDigits: 1, units: kilometres.units))
    }

    private func spoken(_ split: KilometreSplit) -> String {
        let time = spokenDurationText(seconds: split.duration)
        guard split.parts.count > 1 else { return time }
        let parts = split.parts.map { part in
            let distance = switch split.units.distance {
            case .kilometres: "\(Int(part.meters.rounded())) m"
            case .miles: spokenDistanceText(km: part.meters / 1_000, units: split.units)
            }
            return "\(distance) \(part.activity.label.lowercased())"
                + (part.paceSecondsPerKm.map { ", \(spokenPaceText(secondsPerKm: $0, units: split.units))" } ?? "")
        }
        return ([time] + parts).joined(separator: ", ")
    }
}
