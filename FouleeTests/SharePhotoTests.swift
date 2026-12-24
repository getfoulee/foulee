import Testing
import UIKit
@testable import Foulee

/// The photo behind a shared route, reduced before it is drawn (#1592).
@Suite("Share photo")
struct SharePhotoTests {
    /// A JPEG of `width` × `height` pixels, stored with `orientation`.
    private func jpeg(width: Int, height: Int, orientation: UIImage.Orientation = .up) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let drawn = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        let pixels = try #require(drawn.cgImage)
        return try #require(UIImage(cgImage: pixels, scale: 1, orientation: orientation).jpegData(compressionQuality: 0.8))
    }

    @Test("A large landscape photo comes down to 1 500 pixels wide, its shape kept")
    func landscape() throws {
        let reduced = try #require(SharePhoto.reduced(try jpeg(width: 4_000, height: 3_000)))
        #expect(reduced.width == 1_500)
        #expect(reduced.height == 1_125)
    }

    @Test("A large portrait photo comes down to 1 500 pixels high")
    func portrait() throws {
        let reduced = try #require(SharePhoto.reduced(try jpeg(width: 3_000, height: 4_000)))
        #expect(reduced.width == 1_125)
        #expect(reduced.height == 1_500)
    }

    @Test("A photo smaller than the limit keeps its size")
    func small() throws {
        let reduced = try #require(SharePhoto.reduced(try jpeg(width: 400, height: 300)))
        #expect(reduced.width == 400)
        #expect(reduced.height == 300)
    }

    @Test("A photo stored on its side comes out upright")
    func rotated() throws {
        let reduced = try #require(SharePhoto.reduced(try jpeg(width: 400, height: 200, orientation: .right)))
        #expect(reduced.width == 200)
        #expect(reduced.height == 400)
    }

    @Test("Data that is no image gives nothing")
    func unreadable() {
        #expect(SharePhoto.reduced(Data("not a photo".utf8)) == nil)
    }

    @Test("The sheet's photo is the reduced one")
    func thumbnail() async throws {
        let photo = try #require(await SharePhoto.thumbnail(of: try jpeg(width: 4_000, height: 3_000)))
        #expect(photo.size == CGSize(width: 1_500, height: 1_125))
    }
}
