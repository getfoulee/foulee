import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Kilomètres » in the detail (#1213, maquette `docs/design/iphone`,
/// « Détail »): each kilometre's number, a bar per sport and its time; a
/// kilometre astride two sports says each part's distance and pace under its
/// bar, and the kilometre started last is grey, with its distance.
struct WorkoutDetailKilometres: View {
    let kilometres: RouteKilometres

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Kilomètres")
                .textCase(.uppercase)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(1)
                .accessibilityAddTraits(.isHeader)
            ForEach(kilometres.splits) { split in
                row(split)
            }
            if let remainder = kilometres.remainder {
                remainderRow(remainder)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fouleeGlass(cornerRadius: 22)
    }

    private func row(_ split: KilometreSplit) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(verbatim: "\(split.kilometre)")
                .font(FouleeFont.callout.weight(.semibold).monospacedDigit())
                .frame(minWidth: 22, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                bar(split.parts)
                if split.parts.count > 1 {
                    Text(split.parts.map { "\($0.shareText) \($0.activity.label.lowercased())" }.joined(separator: " · "))
                        .font(FouleeFont.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(split.duration.walkClockText)
                .font(FouleeFont.callout.weight(.semibold).monospacedDigit())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Kilomètre \(split.kilometre)"))
        .accessibilityValue(spoken(split))
    }

    /// One capsule per sport, as long as its share of the kilometre.
    private func bar(_ parts: [KilometreSplit.Part]) -> some View {
        GeometryReader { proxy in
            HStack(spacing: 3) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    Capsule()
                        .fill(part.activity.tint)
                        .frame(width: max(4, (proxy.size.width - 3 * CGFloat(parts.count - 1)) * part.meters / 1_000))
                }
            }
        }
        .frame(height: 8)
    }

    private func remainderRow(_ remainder: RouteKilometres.Remainder) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: "+")
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(minWidth: 22, alignment: .leading)
            ProgressCapsule(progress: remainder.meters / 1_000, fill: remainder.activity?.tint ?? ActivityPalette.neutral)
                .frame(height: 8)
            Text((remainder.meters / 1_000).kmText(fractionDigits: 1))
                .font(FouleeFont.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dernier bout")
        .accessibilityValue((remainder.meters / 1_000).kmText(fractionDigits: 1))
    }

    private func spoken(_ split: KilometreSplit) -> String {
        let time = spokenDurationText(seconds: split.duration)
        guard split.parts.count > 1 else { return time }
        let parts = split.parts.map { part in
            "\(Int(part.meters.rounded())) m \(part.activity.label.lowercased())"
                + (part.paceSecondsPerKm.map { ", \(spokenPaceText(secondsPerKm: $0))" } ?? "")
        }
        return ([time] + parts).joined(separator: ", ")
    }
}
