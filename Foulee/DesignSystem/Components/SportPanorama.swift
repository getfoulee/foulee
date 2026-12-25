import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import UIKit

/// A sport's illustration, full width at 432 × 176 (#1412), with the subject on
/// the right and room on the left for a title laid over a dark gradient.
///
/// The image is decoration: VoiceOver skips it and reads the overlay, which
/// must name the sport. Its asset is `FouleeSport_<rawValue>` in the iPhone
/// bundle (`FouleeSports.xcassets`), never per-sport code; when it is missing,
/// the card falls back to the sport's tint and glyph rather than a blank, and
/// a sport Foulée cannot name (`nil`) to the neutral tint and glyph.
struct SportPanorama<Overlay: View>: View {
    /// The illustrations' shape: 432 × 176 points, 1×, 2× and 3×.
    static var aspectRatio: CGFloat { 432 / 176 }
    /// Its corners, a card's, which a card standing in for it shares.
    static var cornerRadius: CGFloat { FouleeRadius.card }

    let sport: SportID?
    let photo: UIImage?
    let overlay: Overlay

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .aspectRatio(Self.aspectRatio, contentMode: .fit)
            if Overlay.self != EmptyView.self {
                // Dark over the left half, where the title stands, and clear
                // by the subject on the right: Soleil and white keep 4.5:1
                // over a bright sky (#1444).
                LinearGradient(
                    stops: [
                        .init(color: FouleeColor.panoramaShade.opacity(0.85), location: 0),
                        .init(color: FouleeColor.panoramaShade.opacity(0.75), location: 0.5),
                        .init(color: FouleeColor.panoramaShade.opacity(0), location: 1)
                    ],
                    startPoint: .leading,
                    endPoint: UnitPoint(x: 0.8, y: 0.5)
                )
                .accessibilityHidden(true)
                overlay
                    .foregroundStyle(.white)
                    // A soft shade under each letter, for the end of a long
                    // title where the gradient thins out.
                    .shadow(color: FouleeColor.panoramaShade.opacity(0.8), radius: 4, y: 1)
                    .padding(16)
            }
        }
        // Behind the whole card, not the box alone: a title taller than the
        // box at a large text size grows the card, and the illustration
        // follows it rather than leaving the gradient bare (#1420).
        .background { backdrop.accessibilityHidden(true) }
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
    }

    @ViewBuilder private var backdrop: some View {
        if let photo {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
        } else {
            fallback
        }
    }

    /// The card before the illustrations: the sport's tint and glyph.
    private var fallback: some View {
        let tint = sport.flatMap { SessionActivity(rawValue: $0.rawValue) }?.tint ?? ActivityPalette.neutral
        return ZStack(alignment: .trailing) {
            LinearGradient(colors: [tint.opacity(0.35), tint.opacity(0.8)], startPoint: .leading, endPoint: .trailing)
            Image(systemName: sport?.descriptor.glyph ?? ActivityGlyph.mixedCardio)
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .padding(.trailing, 28)
        }
    }
}

extension SportPanorama {
    /// The illustration of `sport`, with `overlay` on its left — the sport's
    /// name, a figure.
    init(_ sport: SportID?, @ViewBuilder overlay: () -> Overlay) {
        self.init(sport: sport, photo: sport?.panoramaPhoto(), overlay: overlay())
    }
}

extension SportPanorama where Overlay == EmptyView {
    /// The illustration alone, without a title or a gradient.
    init(_ sport: SportID) {
        self.init(sport: sport, photo: sport.panoramaPhoto(), overlay: EmptyView())
    }
}

extension SportID {
    /// The illustration's asset name, built from the raw value: a new sport
    /// needs an image set, not code.
    var panoramaAssetName: String {
        "FouleeSport_" + rawValue
    }

    /// The illustration in the app bundle, `nil` when it is missing.
    func panoramaPhoto(in bundle: Bundle = .main) -> UIImage? {
        UIImage(named: panoramaAssetName, in: bundle, with: nil)
    }
}
