import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Partager mon bilan » (issue #410): pick the shape, see the picture, send
/// it through the system share sheet with a one-line message.
///
/// The image is rendered here, once per format, rather than inside the share
/// button: `ShareLink` reads its item when the sheet opens, and a render on
/// that path would be redone on every body evaluation.
struct RecapShareSheet: View {
    let recap: Recap
    var onClose: () -> Void

    @State private var format = RecapShareFormat.square
    @State private var image: UIImage?

    private var card: RecapShareCard {
        let period = DateInterval(start: recap.period.start, end: recap.period.end)
        return RecapShareCard(recap: recap, sets: StrengthProgress.setCount(in: SessionDetailStore.all(), during: period))
    }

    var body: some View {
        SharePictureSheetLayout(onClose: onClose) {
            SheetHeader(eyebrow: "Partager", title: .verbatim(card.heading))
            Picker("Format", selection: $format) {
                ForEach(RecapShareFormat.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        } preview: {
            preview
        } share: {
            shareButton
        }
        .task(id: format) { image = ShareRenderer.image(of: RecapShareImage(recap: recap, card: card, format: format)) }
    }

    @ViewBuilder
    private var preview: some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.card, style: .continuous))
                .shadow(color: .black.opacity(0.18), radius: 16, y: 8)
                .accessibilityLabel("Aperçu de l'image partagée : \(card.summary)")
        } else {
            ProgressView()
        }
    }

    @ViewBuilder
    private var shareButton: some View {
        if let image {
            SharePictureLink(
                image: image,
                subject: card.heading,
                message: card.message,
                previewTitle: "\(card.heading) · \(card.periodTitle)"
            )
        }
    }
}

/// The shape both share sheets take (#1458): the controls and the preview
/// scroll, so nothing is cut at large text sizes, while « Partager » stays
/// pinned under them. The preview keeps a share of the visible height rather
/// than whatever the controls leave it.
struct SharePictureSheetLayout<Controls: View, Preview: View, Share: View>: View {
    var onClose: () -> Void
    @ViewBuilder var controls: Controls
    @ViewBuilder var preview: Preview
    @ViewBuilder var share: Share

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                controls
                preview
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.55 }
            }
            .screenColumn()
            .padding(.top, 28)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            share
                .screenColumn()
                .padding(.bottom, 20)
        }
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
        .presentationBackground { SheetBackground() }
    }
}

/// « Partager » under a shared picture: the system share sheet, with its
/// subject and one-line message (issue #410, #1052).
struct SharePictureLink: View {
    let image: UIImage
    let subject: String
    let message: String
    let previewTitle: String

    var body: some View {
        let picture = Image(uiImage: image)
        ShareLink(
            item: picture,
            subject: Text(subject),
            message: Text(message),
            preview: SharePreview(previewTitle, image: picture)
        ) {
            Label("Partager", systemImage: FouleeIcon.share)
                .font(FouleeFont.headline)
                .foregroundStyle(FouleeColor.onAction)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(FouleeColor.buttonGradient, in: Capsule())
                .shadow(color: FouleeColor.action.opacity(0.35), radius: 12, x: 0, y: 8)
        }
        .buttonStyle(.pressable)
    }
}
