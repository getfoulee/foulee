import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The picture of one session sent to friends (#1052): its sport and day,
/// the route drawn without a map, its two or three figures, signed Foulée.
///
/// Drawn for `ImageRenderer`, like `RecapShareImage`: fixed sizes, solid
/// fills, no map tiles (they never load off screen).
struct SessionShareImage: View {
    let summary: WorkoutSummary
    let figures: [SessionFigure]
    let route: [[Coordinate]]
    let format: RecapShareFormat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(summary.activityLabel)
                    .font(.system(size: format.isStory ? 34 : 28, weight: .bold, design: .rounded))
                Text(summary.startedAt.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 14)
            sketch
            Spacer(minLength: 14)
            HStack(alignment: .top, spacing: 8) {
                ForEach(figures) { figure in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(figure.value)
                            .font(.system(size: format.isStory ? 30 : 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(figure.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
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
        let height: CGFloat = format.isStory ? 300 : 190
        let width = format.size.width - (format.isStory ? 56 : 48)
        let lines = RouteSketch.lines(of: route, fitting: CGSize(width: width - 24, height: height - 24))
        if lines.contains(where: { $0.count > 1 }) {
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
    let route: [[Coordinate]]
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
            image = ShareRenderer.image(of: SessionShareImage(summary: summary, figures: figures, route: route, format: format))
        }
    }

    private var spokenSummary: String {
        ([summary.activityLabel] + figures.map { "\($0.spokenValue) \($0.spokenTitle)" }).joined(separator: ", ")
    }
}
