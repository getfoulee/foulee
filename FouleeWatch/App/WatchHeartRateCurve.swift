import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The heart rate of the last three minutes over the zones' bands (#1178,
/// maquette `docs/design/seance-montre`, « Anatomie »): whether the effort is
/// climbing or easing, at a glance, under the session.
///
/// Five bands at the height of their bounds, the zone under way lit, the others
/// faint; the curve in white; « Z4 » beside it in the zone's colour. Before
/// watchOS 27, or before HealthKit's first zone update, the curve runs alone
/// over one faint track with no « Z », and nothing shows before two readings:
/// striped grey bands with no line read as a page still loading (#1328). It is
/// redrawn only when a reading arrives.
struct WatchHeartRateCurve: View {
    let readings: [HeartRateReading]
    let bands: [HeartRateZones.Zone]
    let zone: Int?
    /// What replaces « Z4 » beside the curve: a rest's recovery, « −28 bpm »
    /// (#1229).
    var recovery: Int?

    private static var isCompact: Bool { WatchBoardSize.isCompact }

    /// Nothing to draw yet: no zone, no recovery, fewer than two readings.
    private var isEmpty: Bool { bands.isEmpty && recovery == nil && readings.count < 2 }

    var body: some View {
        if !isEmpty { content }
    }

    private var content: some View {
        HStack(spacing: 6) {
            Canvas { context, size in
                draw(in: &context, size: size)
            }
            .frame(height: Self.isCompact ? 18 : 30)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            if let recovery {
                Text(verbatim: "−\(recovery) bpm")
                    .scaledSystemFont(size: WatchBoardSize.caption, weight: .bold)
                    .foregroundStyle(FouleeColor.success)
            } else if let zone {
                Text(verbatim: "Z\(zone)")
                    .scaledSystemFont(size: WatchBoardSize.caption, weight: .bold)
                    .foregroundStyle(HeartRateZonePalette.color(of: zone))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Fréquence cardiaque des trois dernières minutes"))
        .accessibilityValue(spokenValue)
    }

    private var spokenValue: Text {
        if let recovery { return Text("Récupération : \(recovery) battements de moins") }
        return zone.map { Text("Zone \($0)") } ?? Text("")
    }

    /// The bpm range the bands span: the zones' bounds when known, else the
    /// readings with a margin.
    private var range: ClosedRange<Double> {
        let bpm = readings.map { Double($0.bpm) }
        let lows = bands.compactMap(\.lowerBPM).map(Double.init)
        let highs = bands.compactMap(\.upperBPM).map(Double.init)
        let low = min(lows.min() ?? .infinity, (bpm.min() ?? 100) - 5)
        let high = max(highs.max() ?? -.infinity, (bpm.max() ?? 160) + 5)
        return low...max(high, low + 1)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let range = range
        func y(_ bpm: Double) -> CGFloat {
            size.height * (1 - (bpm - range.lowerBound) / (range.upperBound - range.lowerBound))
        }
        // The bands, lowest zone at the bottom.
        if bands.isEmpty {
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(HeartRateZonePalette.unknown.opacity(0.12)))
        } else {
            for band in bands {
                let top = y(Double(band.upperBPM ?? Int(range.upperBound)))
                let bottom = y(Double(band.lowerBPM ?? Int(range.lowerBound)))
                let rect = CGRect(x: 0, y: top, width: size.width, height: max(0, bottom - top))
                let lit = band.number == zone
                context.fill(Path(rect), with: .color(HeartRateZonePalette.color(of: band.number).opacity(lit ? 0.6 : 0.2)))
            }
        }
        // The curve, over the last three minutes.
        guard let last = readings.last?.date, readings.count > 1 else { return }
        let start = last.addingTimeInterval(-HeartRateTrace.window)
        var curve = Path()
        for (index, reading) in readings.enumerated() {
            let x = size.width * reading.date.timeIntervalSince(start) / HeartRateTrace.window
            let point = CGPoint(x: x, y: y(Double(reading.bpm)))
            if index == 0 { curve.move(to: point) } else { curve.addLine(to: point) }
        }
        context.stroke(curve, with: .color(.white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
    }
}
