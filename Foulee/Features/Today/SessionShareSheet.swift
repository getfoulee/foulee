import FouleeDesignSystem
import FouleeDomain
import PhotosUI
import SwiftUI

/// « Partager » from a session's detail (#1052): pick the shape and the
/// background, see the picture, send it.
///
/// The background (#1238) starts from Réglages › « Parcours partagé »: the map,
/// or the route alone; a photo can take its place for this share. The photo
/// comes through the system picker, so Foulée asks for no access to Photos and
/// sees only the one chosen, kept for this sheet only. With « Parcours seul »,
/// the map is not offered at all (#1452): it would show the start and finish.
struct SessionShareSheet: View {
    let summary: WorkoutSummary
    let figures: [SessionFigure]
    let route: [RouteSegment]
    var onClose: () -> Void

    /// What fills the route's frame.
    enum Background: Hashable, CaseIterable, Identifiable {
        case map
        case plain
        case photo

        var id: Self { self }

        var label: String {
            switch self {
            case .map: String(localized: "Carte")
            case .plain: String(localized: "Sans carte")
            case .photo: String(localized: "Photo")
            }
        }
    }

    @State private var format = RecapShareFormat.square
    /// What the picture may show of the route, from Réglages (#1237).
    private let display = SharedRouteDisplay.stored()
    @State private var background: Background = SharedRouteDisplay.stored() == .routeOnly ? .plain : .map
    @State private var photoItem: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var image: UIImage?

    var body: some View {
        SharePictureSheetLayout(onClose: onClose) {
            SheetHeader(eyebrow: "Partager", title: .verbatim(summary.activityLabel))
            Picker("Format", selection: $format) {
                ForEach(RecapShareFormat.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            Picker("Fond", selection: $background) {
                ForEach(backgrounds) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            if background == .photo {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(photo == nil ? "Choisir une photo" : "Changer de photo", systemImage: FouleeIcon.photo)
                }
            }
        } preview: {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.card, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 16, y: 8)
                    .accessibilityLabel(Text("Aperçu de l'image partagée : \(spokenSummary)"))
            } else {
                ProgressView()
            }
        } share: {
            if let image {
                SharePictureLink(
                    image: image,
                    subject: summary.activityLabel,
                    message: String(localized: "Ma séance de \(summary.activityLabel.lowercased()) avec Foulée."),
                    previewTitle: summary.activityLabel
                )
            }
        }
        .task(id: photoItem) {
            guard let photoItem,
                  let data = try? await photoItem.loadTransferable(type: Data.self) else { return }
            photo = UIImage(data: data)
        }
        // Drawn again when the format, the background or the photo changes.
        .task(id: [AnyHashable(format), AnyHashable(background), AnyHashable(photo)]) {
            image = nil
            let hidingEnds = display == .hiddenEnds
            let size = SessionShareImage.sketchSize(in: format)
            let map = background == .map ? await ShareRouteMap.make(of: route, size: size, hidingEnds: hidingEnds) : nil
            let sketch = hidingEnds ? SharedRoute.hidingEnds(of: route.map(\.coordinates)).flatMap(\.self) : route.map(\.coordinates)
            image = ShareRenderer.image(
                of: SessionShareImage(
                    summary: summary,
                    figures: figures,
                    route: sketch,
                    format: format,
                    map: map,
                    photo: background == .photo ? photo : nil
                )
            )
        }
    }

    /// The backgrounds on offer: never the map with « Parcours seul ».
    private var backgrounds: [Background] {
        display == .routeOnly ? Background.allCases.filter { $0 != .map } : Background.allCases
    }

    private var spokenSummary: String {
        ([summary.activityLabel, spokenDurationText(seconds: summary.durationSeconds)]
            + figures.map { "\($0.spokenValue) \($0.spokenTitle)" }).joined(separator: ", ")
    }
}
