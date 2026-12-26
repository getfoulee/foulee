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

    @Test("The illustration is cut at the card's corners, and whole inside")
    func cornersAreCut() throws {
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 432, height: 176)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 432, height: 176))
        }
        let card = SportPanorama(sport: .walking, photo: photo, overlay: EmptyView()).frame(width: 432)
        let image = try #require(ImageRenderer(content: card).uiImage)
        #expect(try alpha(of: image, at: CGPoint(x: 1, y: 1)) == 0)
        #expect(try alpha(of: image, at: CGPoint(x: 430, y: 174)) == 0)
        #expect(try alpha(of: image, at: CGPoint(x: 216, y: 1)) == 255)
    }

    /// The opacity of one point of `image`, from 0 to 255.
    private func alpha(of image: UIImage, at point: CGPoint) throws -> UInt8 {
        var pixel: [UInt8] = [0, 0, 0, 0]
        let context = try #require(CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        UIGraphicsPushContext(context)
        // UIKit's top-left origin in a context that starts at the bottom.
        context.translateBy(x: 0, y: 1)
        context.scaleBy(x: 1, y: -1)
        image.draw(at: CGPoint(x: -point.x, y: -point.y))
        UIGraphicsPopContext()
        context.flush()
        return pixel[3]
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
