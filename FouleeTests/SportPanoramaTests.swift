import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import Testing
import UIKit
@testable import Foulee

/// Every sport shows its own illustration on the iPhone (#1412), and a missing
/// one never leaves a blank card.
@Suite("Sport panoramas")
struct SportPanoramaTests {
    @Test("Every sport has its illustration in the app, at 432 × 176", arguments: SportID.allCases)
    func everySportHasItsIllustration(sport: SportID) throws {
        let photo = try #require(sport.panoramaPhoto(), "No image set \(sport.panoramaAssetName)")
        #expect(photo.size == CGSize(width: 432, height: 176))
    }

    @Test("The asset is named after the sport's raw value")
    func assetName() {
        #expect(SportID.trailRunning.panoramaAssetName == "FouleeSport_trailRunning")
    }

    @Test("The panorama has a card's corners")
    func cornersAreACards() {
        #expect(SportPanorama<EmptyView>.cornerRadius == FouleeRadius.card)
    }

    @Test("A missing illustration falls back to the sport's tint and glyph")
    func missingIllustrationFallsBack() throws {
        // The test bundle carries no asset catalog.
        let bundle = Bundle(for: BundleMarker.self)
        #expect(SportID.walking.panoramaPhoto(in: bundle) == nil)

        let card = SportPanorama(sport: .walking, photo: nil, overlay: Text(verbatim: "Marche"))
            .frame(width: 390)
        let image = try #require(ImageRenderer(content: card).uiImage)
        #expect(image.size.width == 390)
        #expect(image.size.height > 150)
    }
}

private final class BundleMarker {}
