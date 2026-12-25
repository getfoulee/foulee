import ImageIO
import UIKit

/// The photo chosen behind a shared session's route (#1238), reduced before
/// anything draws it (#1592): a 48 Mpx photo decoded whole weighs close to
/// 200 MB, and the frame it fills is under 1 000 pixels wide.
nonisolated enum SharePhoto {
    /// The reduced photo's long side, in pixels.
    static let longSide = 1_500

    /// `data` as a picture of `longSide` pixels at most, off the main actor
    /// (ADR 0006), or `nil` when it is not an image.
    @concurrent
    static func thumbnail(of data: Data) async -> UIImage? {
        reduced(data).map { UIImage(cgImage: $0) }
    }

    /// The image in `data`, upright, its long side brought down to
    /// `longSide` pixels and never enlarged. ImageIO reads the file at the
    /// reduced size: the full image is never decoded.
    static func reduced(_ data: Data, longSide: Int = longSide) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longSide,
            // Decoded here, not on the main actor at the first draw.
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateWithData(data as CFData, nil).flatMap {
            CGImageSourceCreateThumbnailAtIndex($0, 0, options as CFDictionary)
        }
    }
}
