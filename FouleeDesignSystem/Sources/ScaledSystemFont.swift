import SwiftUI

/// `Font.system(size:)` ignores Dynamic Type. This modifier re-derives the
/// point size through `@ScaledMetric` on `.largeTitle`'s curve: display-scale
/// numerals and glyphs grow with the setting, but less steeply than body
/// text, so tight cells and rings stay usable at accessibility sizes.
///
/// Shared with the watch (issue #600), whose counters were frozen the same way.
private struct ScaledSystemFont: ViewModifier {
    #if os(watchOS)
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #else
    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1
    #endif
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let numeric: Bool
    var display = false

    func body(content: Content) -> some View {
        #if os(watchOS)
        let points = size * LargeTitleCurve.scale(at: dynamicTypeSize)
        #else
        let points = size * scale
        #endif
        content.font(font(size: points))
    }

    /// A counter is set in DM Sans on the iPhone (#1409), in the system's
    /// rounded face on the watch; a display title in DM Sans on the iPhone;
    /// any other text in the system's face.
    private func font(size points: CGFloat) -> Font {
        #if os(iOS)
        // A display title takes a text style's font at its design size, which
        // the system scales on the large title's curve like `scale` would: the
        // accessibility audit sees it follow Dynamic Type, which it does not
        // see through `@ScaledMetric` (#1444).
        if display { return .custom(FouleeFont.face(weight), size: size, relativeTo: .largeTitle) }
        #endif
        guard numeric else { return .system(size: points, weight: weight, design: design) }
        #if os(watchOS)
        return .system(size: points, weight: weight, design: design).monospacedDigit()
        #else
        return FouleeFont.tabular(size: points, weight: weight)
        #endif
    }
}

/// A text style's size in DM Sans with tabular figures (#1409), scaled with
/// Dynamic Type on that style's own curve: figures in a column or a line that
/// updates, at the size of the text around them.
private struct TabularFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let style: Font.TextStyle
    let weight: Font.Weight

    init(style: Font.TextStyle, weight: Font.Weight) {
        self.style = style
        self.weight = weight
        _size = ScaledMetric(wrappedValue: FouleeFont.pointSize(style), relativeTo: style)
    }

    func body(content: Content) -> some View {
        #if os(watchOS)
        content.font(.system(style, weight: weight).monospacedDigit())
        #else
        content.font(FouleeFont.tabular(size: size, weight: weight))
        #endif
    }
}

#if os(watchOS)
/// On watchOS `@ScaledMetric` cannot be trusted: drawn off screen it stays at
/// 1 whatever the environment or the watch's setting, so a
/// `.dynamicTypeSize(_:)` above it changed nothing (#1336). Correcting it by
/// the watch's setting made a picture depend on the simulator it was taken
/// on — « XL » on a 46 mm watch, « L » on a 42 mm one. The environment alone
/// sets the scale: in the app it carries the watch's setting.
private enum LargeTitleCurve {
    static func scale(at size: DynamicTypeSize) -> CGFloat {
        points(size) / points(.large)
    }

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
}
#endif

extension View {
    /// System font frozen at a design point size, rescaled with Dynamic Type.
    public func scaledSystemFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default
    ) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design, numeric: false))
    }

    /// A title larger than `FouleeFont.largeTitle` (the welcome's « Foulée »):
    /// DM Sans at a design point size on the iPhone, rescaled with Dynamic
    /// Type on the large title's curve; the system's face on the watch.
    public func scaledDisplayFont(size: CGFloat, weight: Font.Weight = .bold) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: .default, numeric: false, display: true))
    }

    /// Dynamic Type-aware counterpart of `FouleeFont.numeric`: DM Sans with
    /// tabular figures on the iPhone, rounded on the watch.
    public func scaledNumericFont(size: CGFloat, weight: Font.Weight = .bold) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: .rounded, numeric: true))
    }

    /// `FouleeFont`'s `style` with tabular figures and proportional
    /// punctuation: figures that line up, in a column or as they change.
    public func tabularFont(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> some View {
        modifier(TabularFont(style: style, weight: weight))
    }
}
