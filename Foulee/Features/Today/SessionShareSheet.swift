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
///
/// The photo is reduced off the main actor before anything draws it, and the
/// map's snapshot is kept for the life of the sheet (#1592). When Plans cannot
/// draw the map, « Carte » stays chosen, the route is drawn alone and the
/// sheet says so.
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

    @State private var format = RecapShareFormat.portrait
    /// What the picture may show of the route, from Réglages (#1237).
    private let display = PreferencesSnapshot.stored.sharedRouteDisplay
    @State private var background: Background = PreferencesSnapshot.stored.sharedRouteDisplay == .routeOnly ? .plain : .map
    @State private var photoItem: PhotosPickerItem?
    @State private var photo: UIImage?
    /// The last photo chosen could not be read (iCloud, format).
    @State private var photoUnreadable = false
    /// The photo chosen is being read and reduced.
    @State private var photoLoading = false
    /// The map's snapshot per format, whose frames differ: going from
    /// « Carte » to « Photo » and back asks Plans once.
    @State private var maps: [RecapShareFormat: ShareRouteMap] = [:]
    /// Plans could not draw the map asked for last.
    @State private var mapUnavailable = false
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
            if background == .map, mapUnavailable {
                Text("Carte indisponible pour le moment. Le parcours est tracé seul.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } preview: {
            if background == .photo, photoLoading {
                ProgressView()
            } else if needsPhoto {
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
            if let image, !needsPhoto, !(background == .photo && photoLoading) {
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
            photoLoading = true
            let data = try? await photoItem.loadTransferable(type: Data.self)
            let loaded: UIImage? = if let data { await SharePhoto.thumbnail(of: data) } else { nil }
            // Another photo was picked meanwhile: its own task answers.
            guard !Task.isCancelled else { return }
            photoLoading = false
            photoUnreadable = loaded == nil
            if let loaded { photo = loaded }
        }
        // Drawn again when the format, the background or the photo changes.
        .task(id: [AnyHashable(format), AnyHashable(background), AnyHashable(photo)]) {
            image = nil
            let hidingEnds = display == .hiddenEnds
            let map = background == .map ? await routeMap(in: format) : nil
            guard !Task.isCancelled else { return }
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

    /// The map under the route in `format`: the one already made for this
    /// sheet, or a new snapshot. A failure is not kept, so choosing « Carte »
    /// again asks Plans again.
    private func routeMap(in format: RecapShareFormat) async -> ShareRouteMap? {
        if let kept = maps[format] {
            mapUnavailable = false
            return kept
        }
        let size = SessionShareImage.sketchSize(in: format)
        switch await ShareRouteMap.make(of: route, size: size, hidingEnds: display == .hiddenEnds) {
        case .drawn(let map):
            maps[format] = map
            mapUnavailable = false
            return map
        case .noRoute:
            mapUnavailable = false
            return nil
        case .unavailable:
            // A snapshot cancelled by another choice says nothing of Plans.
            mapUnavailable = !Task.isCancelled
            return nil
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
