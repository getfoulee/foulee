import SwiftUI
#if os(watchOS)
import WatchKit
#endif

/// `Font.system(size:)` ignores Dynamic Type. This modifier re-derives the
/// point size through `@ScaledMetric` on `.largeTitle`'s curve: display-scale
/// numerals and glyphs grow with the setting, but less steeply than body
/// text, so tight cells and rings stay usable at accessibility sizes.
///
/// Shared with the watch (issue #600), whose counters were frozen the same way.
private struct ScaledSystemFont: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let numeric: Bool

    func body(content: Content) -> some View {
        let points = size * scale * LargeTitleCurve.environmentCorrection(for: dynamicTypeSize)
        let font = Font.system(size: points, weight: weight, design: design)
        content.font(numeric ? font.monospacedDigit() : font)
    }
}

/// On watchOS `@ScaledMetric` follows the watch's own text size setting and
/// never the environment's: a `.dynamicTypeSize(_:)` above it, or a test
/// drawing at another size, changed nothing — the XXL picture of the board
/// matched the default one byte for byte (#1336). The ratio between the
/// environment's size and the setting's brings the environment back; it is
/// 1 whenever they agree, as they do in the app. iOS needs no correction.
private enum LargeTitleCurve {
    @MainActor
    static func environmentCorrection(for size: DynamicTypeSize) -> CGFloat {
        #if os(watchOS)
        guard let setting = settingSize else { return 1 }
        return points(size) / points(setting)
        #else
        return 1
        #endif
    }

    #if os(watchOS)
    /// The watch's text size setting, « UICTContentSizeCategoryXL ».
    @MainActor
    private static var settingSize: DynamicTypeSize? {
        let name = WKInterfaceDevice.current().preferredContentSizeCategory
        return settingSizes[name.replacingOccurrences(of: "UICTContentSizeCategory", with: "")]
    }

    private static let settingSizes: [String: DynamicTypeSize] = [
        "XS": .xSmall, "S": .small, "M": .medium, "L": .large, "XL": .xLarge, "XXL": .xxLarge, "XXXL": .xxxLarge,
        "AccessibilityM": .accessibility1, "AccessibilityL": .accessibility2, "AccessibilityXL": .accessibility3,
        "AccessibilityXXL": .accessibility4, "AccessibilityXXXL": .accessibility5,
    ]

    /// `.largeTitle`'s point size at each step (Human Interface Guidelines).
    private static func points(_ size: DynamicTypeSize) -> CGFloat {
        switch size {
        case .xSmall: 31
        case .small: 32
        case .medium: 33
        case .large: 34
        case .xLarge: 36
        case .xxLarge: 38
        case .xxxLarge: 40
        case .accessibility1: 44
        case .accessibility2: 48
        case .accessibility3: 52
        case .accessibility4: 56
        case .accessibility5: 60
        @unknown default: 34
        }
    }
    #endif
}

extension View {
    /// System font frozen at a design point size, rescaled with Dynamic Type.
    public func scaledSystemFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default
    ) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design, numeric: false))
    }

    /// Dynamic Type-aware counterpart of `FouleeFont.numeric`.
    public func scaledNumericFont(size: CGFloat, weight: Font.Weight = .bold) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: .rounded, numeric: true))
    }
}
