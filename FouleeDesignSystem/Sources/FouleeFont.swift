import SwiftUI
#if os(iOS)
import os
import UIKit
#endif

/// Type ramp matching the design's `.t-largetitle … .t-caption` classes.
/// Every token is text-style relative, so it tracks the user's Dynamic Type
/// setting; the weights mirror the original fixed-size design at the
/// default (Large) size.
///
/// On the iPhone, its widgets and its Live Activity, the ramp is set in DM
/// Sans (#1409), the face of the redesign, embedded in each of their bundles
/// in its two weights, Regular 400 and Bold 700. The sizes are those of the
/// system's text styles at the default size, from which DM Sans scales like
/// them. The watch keeps the system's face.
///
/// Text and labels keep DM Sans's proportional figures. Figures that must
/// line up — a counter, a column — go through `numeric`, `scaledNumericFont`
/// or `tabularFont`: DM Sans's `tnum` also gives the space, the comma and the
/// colon a digit's width (« 6 , 1  km »), so those turn on its stylistic set
/// 10, « Proportional punctuation », beside it.
public enum FouleeFont {
    public static let largeTitle = text(.largeTitle, weight: .bold)
    public static let title2 = text(.title2, weight: .bold)
    public static let title3 = text(.title3, weight: .semibold)
    public static let headline = text(.headline, weight: .semibold)
    /// The line under a screen's title (« Bouge un peu, chaque jour. »,
    /// « minutes » beside the goal): the title-3 size in Regular, a step
    /// above the body without competing with the title.
    public static let lead = text(.title3, weight: .regular)
    public static let body = text(.body, weight: .regular)
    public static let callout = text(.callout, weight: .regular)
    public static let subheadline = text(.subheadline, weight: .regular)
    public static let footnote = text(.footnote, weight: .regular)
    public static let caption = text(.caption, weight: .regular)
    /// The smallest step, 11 pt at the default size: the floor for a
    /// widget's caption (#1336).
    public static let caption2 = text(.caption2, weight: .regular)

    /// Tabular digits — for big counters and timers: rounded on the watch.
    /// Frozen at `size`: shipping views must go through `scaledNumericFont`
    /// so the counter tracks Dynamic Type, unless drawn off screen at fixed
    /// dimensions, like a widget's or a shared image's.
    public static func numeric(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        #if os(watchOS)
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
        #else
        tabular(size: size, weight: weight)
        #endif
    }

    /// Text at a fixed design size, deaf to Dynamic Type: only for a picture
    /// drawn off screen at fixed dimensions, like the shared images (#1440).
    /// DM Sans on the iPhone, the system's face on the watch.
    public static func fixed(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        #if os(watchOS)
        .system(size: size, weight: weight)
        #else
        .custom(face(weight), fixedSize: size)
        #endif
    }

    /// The point size of `style` at the default text size, where DM Sans
    /// starts from before Dynamic Type scales it.
    static func pointSize(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }

    private static func text(_ style: Font.TextStyle, weight: Font.Weight) -> Font {
        #if os(watchOS)
        .system(style, weight: weight)
        #else
        .custom(face(weight), size: pointSize(style), relativeTo: style)
        #endif
    }

    #if os(iOS)
    /// DM Sans at `size`, its digits tabular and its punctuation not.
    ///
    /// Built once for each face and half point (#1483): `scaledNumericFont`
    /// and `tabularFont` ask at every render, the session clock every second,
    /// and a font made anew from a `CTFont` is not equal to the last one, so
    /// SwiftUI would lay the text out again each time.
    static func tabular(size: CGFloat, weight: Font.Weight) -> Font {
        let key = TabularKey(face: face(weight), halfPoints: Int((size * 2).rounded()))
        return tabularFonts.withLock { fonts in
            if let font = fonts[key] { return font }
            let font = makeTabular(face: key.face, size: CGFloat(key.halfPoints) / 2)
            fonts[key] = font
            return font
        }
    }

    private struct TabularKey: Hashable {
        let face: String
        let halfPoints: Int
    }

    private static let tabularFonts = OSAllocatedUnfairLock<[TabularKey: Font]>(initialState: [:])

    private static func makeTabular(face: String, size: CGFloat) -> Font {
        let features: [[UIFontDescriptor.FeatureKey: Any]] = ["tnum", "ss10"].map { tag in
            [
                UIFontDescriptor.FeatureKey(rawValue: kCTFontOpenTypeFeatureTag as String): tag,
                UIFontDescriptor.FeatureKey(rawValue: kCTFontOpenTypeFeatureValue as String): 1
            ]
        }
        let descriptor = UIFontDescriptor(name: face, size: size)
            .addingAttributes([.featureSettings: features])
        return Font(UIFont(descriptor: descriptor, size: size) as CTFont)
    }

    /// The face of `weight`: DM Sans comes in two, so a semibold or heavier
    /// title is set in Bold, anything lighter in Regular.
    static func face(_ weight: Font.Weight) -> String {
        [.semibold, .bold, .heavy, .black].contains(weight) ? "DMSans-Bold" : "DMSans-Regular"
    }
    #endif
}
