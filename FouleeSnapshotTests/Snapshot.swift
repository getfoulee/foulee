import CoreGraphics
#if os(iOS)
import CoreText
#endif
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
/// keeps its own set. A run on a system with no set skips the pictures
/// (`Snapshot.isComparable`) rather than failing each on fonts, and fails
/// once, by name (`Snapshot.requireReferences`): a new system must not turn
/// the suite green by comparing nothing.
///
/// Recording: a missing reference is written and the test fails, so a new
/// one is looked at before it is committed; `SNAPSHOT_RECORD=1` rewrites them
/// all (`TEST_RUNNER_SNAPSHOT_RECORD=1 xcodebuild test …`).
nonisolated enum Snapshot {
    /// The look a picture is taken in.
    struct Look: Sendable {
        var colorScheme: ColorScheme = .light
        var dynamicType: DynamicTypeSize = defaultDynamicType

        static let light = Look()
        static let dark = Look(colorScheme: .dark)
        /// The text size a device starts at: « L » on the iPhone, « XL » on
        /// the 45–46 mm watch the watch pictures are taken on (#1336).
        #if os(watchOS)
        static let defaultDynamicType = DynamicTypeSize.xLarge
        #else
        static let defaultDynamicType = DynamicTypeSize.large
        #endif

        /// « Dynamic Type XXL » (#728).
        static let largeText = Look(dynamicType: .xxLarge)
        /// The two a Home Screen or Lock Screen picture is taken in. The
        /// widgets and the Live Activity sit on Encre in every mode
        /// (`onWidgetNight`, `onInk`): their dark picture is the light one
        /// bit for bit, and is not taken.
        static let all = [light, largeText]

        var suffix: String {
            let scheme = colorScheme == .dark ? "dark" : "light"
            return dynamicType == Self.defaultDynamicType ? scheme : "\(scheme)-xxl"
        }
    }

    /// The locale every picture is drawn in, unless it names another: the
    /// few `en_US` ones show a figure in the units of that region (#1676).
    static let french = Locale(identifier: "fr_FR")
    static let american = Locale(identifier: "en_US")

    /// Fixed whatever the simulator's screen, so a reference does not depend
    /// on the device model the run picked.
    static let scale: CGFloat = 2
    /// A channel further apart than this marks the pixel as different:
    /// anti-aliasing moves edges by less.
    static let channelTolerance = 24
    /// The share of different pixels a picture may have and still match: an
    /// edge drawn a shade apart, not a word. A short word in the smallest
    /// face is about 500 pixels; this lets 230 through on a small widget and
    /// 495 on a medium one, where 1 % let 2 475. No picture holds a text the
    /// system resolves against its own clock to the second: a relative date
    /// is taken minutes from a change (`WidgetSnapshotTests.measuredAt`).
    static let pixelTolerance = 0.002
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

    /// Fails, once and by name, on a system that has no references: the
    /// pictures are then skipped, and nothing else would say so.
    static func requireReferences(testFile: String = #filePath, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(
            isComparable(testFile: testFile),
            """
            No snapshot references for \(system): no picture is compared. Record them with \
            SNAPSHOT_RECORD=1, look at each, and commit \(directory(for: testFile).path()).
            """,
            sourceLocation: sourceLocation
        )
    }

    /// Draws `view` at `size` in `look` and checks it against its reference.
    @MainActor
    static func check(
        _ view: some View,
        named name: String,
        size: CGSize,
        look: Look = .light,
        locale: Locale = french,
        testFile: String = #filePath,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        var image = try #require(
            render(view, size: size, look: look, locale: locale), "The view could not be drawn", sourceLocation: sourceLocation
        )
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
            guard let redrawn = render(view, size: size, look: look, locale: locale),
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

    /// Draws `view`, then copies its pixels into memory this helper owns.
    ///
    /// `ImageRenderer.cgImage` lives in an IOSurface. On a busy simulator its
    /// pixels can be unreadable for a while: drawing the picture gives
    /// nothing and encoding it fails (`imagePNG_write_error_break`), so every
    /// comparison found 100 % of the pixels different, redraws included,
    /// while the picture attached a few seconds later matched its reference.
    /// A picture read back empty is drawn again after a pause instead.
    @MainActor
    static func render(_ view: some View, size: CGSize, look: Look, locale: Locale = french) -> CGImage? {
        #if os(iOS)
        _ = fontsRegistered
        #endif
        let renderer = ImageRenderer(
            content: view
                .frame(width: size.width, height: size.height)
                .environment(\.colorScheme, look.colorScheme)
                .environment(\.dynamicTypeSize, look.dynamicType)
                .environment(\.locale, locale)
        )
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(size)
        for attempt in 0...unreadableRedraws {
            if attempt > 0 {
                // Lets the main run loop deliver what the surface waits for.
                RunLoop.main.run(until: Date(timeIntervalSinceNow: unreadablePause))
            }
            if let drawn = renderer.cgImage, let copy = Bitmap.copy(drawn) { return copy }
        }
        return nil
    }

    #if os(iOS)
    /// DM Sans, which the widgets and the Live Activity draw with (#1409):
    /// their extensions register it from their Info.plist, this test bundle
    /// has none, so without it a picture fell back to the system's face and
    /// lost DM Sans's weights (#1421). Registered once, for the process.
    private static let fontsRegistered: Bool = {
        let fonts = Bundle(for: BundleToken.self).urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        return fonts.allSatisfy { CTFontManagerRegisterFontsForURL($0 as CFURL, .process, nil) }
    }()

    private final class BundleToken {}
    #endif

    /// How many times a picture read back empty is drawn again, and the
    /// pause before each: at most 5 s, against the 11 s a test took on the
    /// busiest CI runs.
    static let unreadableRedraws = 10
    static let unreadablePause: TimeInterval = 0.5

    /// Decoded at once, from bytes already read, so a reference is never a
    /// lazily decoded picture whose pixels come later, or never.
    private static func load(_ url: URL) -> CGImage? {
        guard let data = try? Data(contentsOf: url),
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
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

/// The one pixel layout every picture is read in, `ImageRenderer`'s own:
/// 8-bit sRGB RGBA, premultiplied, so a copy changes no pixel.
nonisolated private enum Bitmap {
    static let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    static let info = CGImageAlphaInfo.premultipliedLast.rawValue

    /// `image` in memory of its own, or nil when it reads back fully
    /// transparent: every picture taken has a background, so an empty one
    /// is a surface that could not be read, not a drawing.
    static func copy(_ image: CGImage) -> CGImage? {
        guard let bytes = pixels(image, width: image.width, height: image.height),
              stride(from: 3, to: bytes.count, by: 4).contains(where: { bytes[$0] != 0 }) else { return nil }
        return Self.image(bytes, width: image.width, height: image.height)
    }

    static func pixels(_ image: CGImage, width: Int, height: Int) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = buffer.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(
                data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: space, bitmapInfo: info
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? buffer : nil
    }

    static func image(_ bytes: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: info),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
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
        guard let lhs = Bitmap.pixels(expected, width: width, height: height),
              let rhs = Bitmap.pixels(actual, width: width, height: height) else { return nil }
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
        diffImage = Bitmap.image(diff, width: width, height: height)
    }
}
