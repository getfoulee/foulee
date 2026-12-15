import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The picture of one session sent to friends (#1052): its sport and day,
/// the route on its map like the session's detail (#1236), its two or three
/// figures, signed Foulée.
///
/// Drawn for `ImageRenderer`, like `RecapShareImage`: fixed sizes, solid
/// fills; the map is a snapshot made beforehand (`ShareRouteMap`), since
/// `ImageRenderer` never loads map tiles. Without it, the route alone.
struct SessionShareImage: View {
    let summary: WorkoutSummary
    let figures: [SessionFigure]
    let route: [[Coordinate]]
    let format: RecapShareFormat
    var map: ShareRouteMap?

    /// The distance, said big beside the title (#1236).
    private var lead: SessionFigure? { figures.first { $0.kind == .distance } }

    /// One row under the map: the duration, then the sport's other figures,
    /// four at most.
    private var shown: [(value: String, title: String)] {
        Array(([(summary.durationSeconds.walkClockText, String(localized: "Durée"))]
            + figures.filter { $0.kind != .distance }.map { ($0.value, $0.title) }).prefix(4))
    }

    /// The size of the route's frame in `format`.
    static func sketchSize(in format: RecapShareFormat) -> CGSize {
        CGSize(width: format.size.width - (format.isStory ? 56 : 48), height: format.isStory ? 300 : 190)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(summary.activityLabel)
                        .font(.system(size: format.isStory ? 34 : 28, weight: .bold, design: .rounded))
                    Text(summary.startedAt.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if let lead {
                    Text(lead.value)
                        .font(.system(size: format.isStory ? 34 : 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            Spacer(minLength: 14)
            sketch
            Spacer(minLength: 14)
            // The duration, then the sport's figures, on one row (#1236).
            HStack(alignment: .top, spacing: 8) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, figure in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(figure.value)
                            .font(.system(size: format.isStory ? 24 : 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(figure.title)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Spacer(minLength: 12)
            ShareSignature()
        }
        .padding(format.isStory ? 28 : 24)
        .frame(width: format.size.width, height: format.size.height, alignment: .topLeading)
        .background(SheetBackground())
    }

    /// The route, or the sport's glyph for a session without one.
    @ViewBuilder
    private var sketch: some View {
        let size = Self.sketchSize(in: format)
        let (width, height) = (size.width, size.height)
        let lines = RouteSketch.lines(of: route, fitting: CGSize(width: width - 24, height: height - 24))
        if let map {
            ZStack {
                Image(uiImage: map.image)
                    .resizable()
                ForEach(Array(map.strokes.enumerated()), id: \.offset) { _, stroke in
                    Path { $0.addLines(stroke.points) }
                        .stroke(.white, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                    Path { $0.addLines(stroke.points) }
                        .stroke(stroke.tint, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                }
                ForEach(Array(map.kilometres.enumerated()), id: \.offset) { index, point in
                    KilometrePastille(number: index + 1)
                        .position(point)
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        } else if lines.contains(where: { $0.count > 1 }) {
            Path { path in
                for line in lines where line.count > 1 {
                    path.addLines(line)
                }
            }
            .stroke(FouleeColor.accentGradient, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            .padding(12)
            .frame(width: width, height: height)
            .background(Color.gray.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        } else {
            Image(systemName: summary.activityIcon)
                .font(.system(size: 72, weight: .semibold))
                .foregroundStyle(FouleeColor.accentGradient)
                .frame(width: width, height: height)
                .background(Color.gray.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
}

/// « Partager » from a session's detail (#1052): pick the shape, see the
/// picture, send it.
struct SessionShareSheet: View {
    let summary: WorkoutSummary
    let figures: [SessionFigure]
    let route: [RouteSegment]
    var onClose: () -> Void

    @State private var format = RecapShareFormat.square
    @State private var image: UIImage?

    var body: some View {
        VStack(spacing: 18) {
            SheetHeader(eyebrow: "Partager", title: .verbatim(summary.activityLabel))
            Picker("Format", selection: $format) {
                ForEach(RecapShareFormat.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 16, y: 8)
                    .frame(maxHeight: .infinity)
                    .accessibilityLabel(Text("Aperçu de l'image partagée : \(spokenSummary)"))
                SharePictureLink(
                    image: image,
                    subject: summary.activityLabel,
                    message: String(localized: "Ma séance de \(summary.activityLabel.lowercased()) avec Foulée."),
                    previewTitle: summary.activityLabel
                )
            } else {
                ProgressView()
                    .frame(maxHeight: .infinity)
            }
        }
        .screenColumn()
        .padding(.top, 28)
        .padding(.bottom, 20)
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
        .presentationBackground { SheetBackground() }
        .task(id: format) {
            image = nil
            // What the picture may show of the route, from Réglages (#1237).
            let display = SharedRouteDisplay.stored()
            let size = SessionShareImage.sketchSize(in: format)
            let map = display == .routeOnly ? nil : await ShareRouteMap.make(of: route, size: size, hidingEnds: display == .hiddenEnds)
            let sketch = display == .hiddenEnds ? SharedRoute.hidingEnds(of: route.map(\.coordinates)) : route.map(\.coordinates)
            image = ShareRenderer.image(
                of: SessionShareImage(summary: summary, figures: figures, route: sketch, format: format, map: map)
            )
        }
    }

    private var spokenSummary: String {
        ([summary.activityLabel, spokenDurationText(seconds: summary.durationSeconds)]
            + figures.map { "\($0.spokenValue) \($0.spokenTitle)" }).joined(separator: ", ")
    }
}
