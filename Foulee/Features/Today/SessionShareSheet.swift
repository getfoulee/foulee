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
/// « Photo » with no photo yet shows the picker in place of the preview, and
/// nothing to share (#1455): a picture without its background is not the one
/// meant.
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
    /// The last photo chosen could not be read (iCloud, format).
    @State private var photoUnreadable = false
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
            if background == .photo, photo != nil {
                photoPicker("Changer de photo")
            }
            if background == .photo, photoUnreadable {
                Text("Photo illisible. Choisis-en une autre.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } preview: {
            if needsPhoto {
                photoPicker("Choisir une photo")
                    .frame(maxHeight: .infinity)
            } else if let image {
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
            if let image, !needsPhoto {
                SharePictureLink(
                    image: image,
                    subject: summary.activityLabel,
                    message: String(localized: "Ma séance de \(summary.activityLabel.lowercased()) avec Foulée."),
                    previewTitle: summary.activityLabel
                )
            }
        }
        .task(id: photoItem) {
            guard let photoItem else { return }
            let data = try? await photoItem.loadTransferable(type: Data.self)
            guard let loaded = data.flatMap(UIImage.init(data:)) else {
                photoUnreadable = true
                return
            }
            photoUnreadable = false
            photo = loaded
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

    /// « Photo » chosen, and no photo to put behind the route yet.
    private var needsPhoto: Bool {
        background == .photo && photo == nil
    }

    /// The system picker: Foulée sees only the photo chosen.
    private func photoPicker(_ title: LocalizedStringResource) -> some View {
        PhotosPicker(selection: $photoItem, matching: .images) {
            ActionPillLabel(title: title, systemIcon: FouleeIcon.photo, style: .secondary)
        }
        .buttonStyle(.pressable)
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
