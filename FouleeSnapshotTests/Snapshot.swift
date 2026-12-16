import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers

/// A picture of a view checked against the one committed beside the tests
/// (#728), without a third-party library: `ImageRenderer` draws the view at a
/// fixed size, scale, colour scheme, text size and locale, and the pixels are
/// compared with a tolerance for anti-aliasing.
///
/// The references live in `__Snapshots__/<OS><major>/` next to the test
/// file: a system's fonts change their pixels between major versions, so each
/// keeps its own set. A run on a system with no set skips the test
/// (`Snapshot.isComparable`) rather than failing on fonts.
///
/// Recording: a missing reference is written and the test fails, so a new
/// one is looked at before it is committed; `SNAPSHOT_RECORD=1` rewrites them
/// all (`TEST_RUNNER_SNAPSHOT_RECORD=1 xcodebuild test …`).
nonisolated enum Snapshot {
    /// The look a picture is taken in.
    struct Look: Sendable {
        var colorScheme: ColorScheme = .light
        var dynamicType: DynamicTypeSize = .large

        static let light = Look()
        static let dark = Look(colorScheme: .dark)
        /// « Dynamic Type XXL » (#728).
        static let largeText = Look(dynamicType: .xxLarge)
        /// The three a Home Screen picture is taken in.
        static let all = [light, dark, largeText]

        var suffix: String {
            let scheme = colorScheme == .dark ? "dark" : "light"
            return dynamicType == .large ? scheme : "\(scheme)-xxl"
        }
    }

    /// Fixed whatever the simulator's screen, so a reference does not depend
    /// on the device model the run picked.
    static let scale: CGFloat = 2
    /// A channel further apart than this marks the pixel as different:
    /// anti-aliasing moves edges by less.
    static let channelTolerance = 24
    /// The share of different pixels a picture may have and still match: a
    /// glyph or two of a relative date, a sub-pixel shift of a line.
    static let pixelTolerance = 0.01
    /// How many times a picture that does not match is drawn again.
    static let redraws = 2

    static var isRecording: Bool { ProcessInfo.processInfo.environment["SNAPSHOT_RECORD"] == "1" }

    /// « iOS27 », « watchOS27 ».
    static var system: String {
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        #if os(watchOS)
        return "watchOS\(major)"
        #else
        return "iOS\(major)"
        #endif
    }

    static func directory(for testFile: String) -> URL {
        URL(filePath: testFile).deletingLastPathComponent()
            .appending(path: "__Snapshots__", directoryHint: .isDirectory)
            .appending(path: system, directoryHint: .isDirectory)
    }

    /// Whether this system has references to compare with, or is recording.
    static func isComparable(testFile: String = #filePath) -> Bool {
        isRecording || FileManager.default.fileExists(atPath: directory(for: testFile).path())
    }

    /// Draws `view` at `size` in `look` and checks it against its reference.
    @MainActor
    static func check(
        _ view: some View,
        named name: String,
        size: CGSize,
        look: Look = .light,
        testFile: String = #filePath,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        var image = try #require(render(view, size: size, look: look), "The view could not be drawn", sourceLocation: sourceLocation)
        let file = "\(name)-\(look.suffix).png"
        let reference = directory(for: testFile).appending(path: file)
        guard !isRecording, let expected = load(reference) else {
            try record(image, at: reference)
            Issue.record("Reference recorded at \(reference.path()): look at it, then commit it.", sourceLocation: sourceLocation)
            return
        }
        // Drawn again before failing: on a simulator still busy with its
        // first boot, a first picture can come back incomplete.
        var comparison = try #require(Comparison(expected: expected, actual: image), sourceLocation: sourceLocation)
        for _ in 0..<redraws where !comparison.matches {
            guard let redrawn = render(view, size: size, look: look),
                  let again = Comparison(expected: expected, actual: redrawn) else { continue }
            (image, comparison) = (redrawn, again)
        }
        guard !comparison.matches else { return }
        if let actual = png(image) { Attachment.record(actual, named: "actual-\(file)", sourceLocation: sourceLocation) }
        if let diff = comparison.diffImage.flatMap(png) { Attachment.record(diff, named: "diff-\(file)", sourceLocation: sourceLocation) }
        Issue.record(
            """
            \(file) differs from its reference: \(comparison.summary). \
            Set SNAPSHOT_RECORD=1 to record it again if the change is wanted.
            """,
            sourceLocation: sourceLocation
        )
    }

    @MainActor
    static func render(_ view: some View, size: CGSize, look: Look) -> CGImage? {
        let renderer = ImageRenderer(
            content: view
                .frame(width: size.width, height: size.height)
                .environment(\.colorScheme, look.colorScheme)
                .environment(\.dynamicTypeSize, look.dynamicType)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        )
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.cgImage
    }

    private static func load(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private static func record(_ image: CGImage, at url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try #require(png(image))
        try data.write(to: url)
    }

    static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

/// Two pictures pixel by pixel, both redrawn in one sRGB RGBA layout so the
/// encoding of the stored PNG does not count.
nonisolated private struct Comparison {
    let width: Int
    let height: Int
    let sizeDiffers: Bool
    let differing: Int
    let diffImage: CGImage?

    var differingShare: Double { sizeDiffers ? 1 : Double(differing) / Double(max(width * height, 1)) }

    var matches: Bool { !sizeDiffers && differingShare <= Snapshot.pixelTolerance }

    var summary: String {
        sizeDiffers
            ? "the size changed"
            : String(format: "%.2f %% of the pixels (%d)", differingShare * 100, differing)
    }

    init?(expected: CGImage, actual: CGImage) {
        width = actual.width
        height = actual.height
        sizeDiffers = expected.width != actual.width || expected.height != actual.height
        guard let lhs = Self.pixels(expected, width: width, height: height),
              let rhs = Self.pixels(actual, width: width, height: height) else { return nil }
        var diff = [UInt8](repeating: 0, count: lhs.count)
        var count = 0
        for pixel in stride(from: 0, to: lhs.count, by: 4) {
            let delta = (0..<4).map { abs(Int(lhs[pixel + $0]) - Int(rhs[pixel + $0])) }.max() ?? 0
            guard delta > Snapshot.channelTolerance else { continue }
            count += 1
            // The different pixels in red, on a transparent picture.
            diff[pixel] = 255
            diff[pixel + 3] = 255
        }
        differing = count
        diffImage = Self.image(diff, width: width, height: height)
    }

    private static func pixels(_ image: CGImage, width: Int, height: Int) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = buffer.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(
                data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? buffer : nil
    }

    private static func image(_ bytes: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}
