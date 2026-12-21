import SwiftUI

/// Type ramp matching the design's `.t-largetitle … .t-caption` classes.
/// Every token is text-style relative, so it tracks the user's Dynamic Type
/// setting; the weights mirror the original fixed-size design at the
/// default (Large) size.
///
/// On the iPhone, its widgets and its Live Activity, the ramp is set in DM
/// Sans (#1409), the face of the redesign, embedded in each of their bundles
/// in its two weights, Regular 400 and Bold 700, with tabular figures so a
/// counter does not shift as it runs. The sizes are those of the system's
/// text styles at the default size, from which DM Sans scales like them. The
/// watch keeps the system's face.
public enum FouleeFont {
    public static let largeTitle = text(.largeTitle, size: 34, weight: .bold)
    public static let title2 = text(.title2, size: 22, weight: .bold)
    public static let title3 = text(.title3, size: 20, weight: .semibold)
    public static let headline = text(.headline, size: 17, weight: .semibold)
    public static let body = text(.body, size: 17, weight: .regular)
    public static let callout = text(.callout, size: 16, weight: .regular)
    public static let subheadline = text(.subheadline, size: 15, weight: .regular)
    public static let footnote = text(.footnote, size: 13, weight: .regular)
    public static let caption = text(.caption, size: 12, weight: .regular)
    /// The smallest step, 11 pt at the default size: the floor for a
    /// widget's caption (#1336).
    public static let caption2 = text(.caption2, size: 11, weight: .regular)

    /// Tabular digits — for big counters and timers: rounded on the watch.
    /// Frozen at `size`: shipping views must go through `scaledNumericFont`
    /// so the counter tracks Dynamic Type.
    public static func numeric(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        #if os(watchOS)
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
        #else
        .custom(face(weight), fixedSize: size).monospacedDigit()
        #endif
    }

    /// The face of `weight`: DM Sans comes in two, so a semibold or heavier
    /// title is set in Bold, anything lighter in Regular.
    static func face(_ weight: Font.Weight) -> String {
        [.semibold, .bold, .heavy, .black].contains(weight) ? "DMSans-Bold" : "DMSans-Regular"
    }

    private static func text(_ style: Font.TextStyle, size: CGFloat, weight: Font.Weight) -> Font {
        #if os(watchOS)
        .system(style, weight: weight)
        #else
        .custom(face(weight), size: size, relativeTo: style).monospacedDigit()
        #endif
    }
}
