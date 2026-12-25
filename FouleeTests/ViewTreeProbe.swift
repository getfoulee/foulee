import Foundation
import SwiftUI
import Testing

/// Finds a view inside an already-built SwiftUI tree.
///
/// A `body` is a plain struct holding its children, so `Mirror` can answer
/// "which screen did this branch build?" and "what closure did this container
/// wire up?" — the only way to assert on a `@ViewBuilder` `switch` or on a
/// callback passed down a hierarchy, short of a UI test. #221 shipped with
/// both of those uncovered: the step → screen mapping and the onboarding gate
/// could each be rewired with the whole suite still green.
///
/// It reads the tree SwiftUI *would* render and never renders it: no layout,
/// no `onAppear`, no `@State` updates. Anything a container stores as a
/// closure — `ForEach`'s rows, most notably — is absent from the tree and has
/// to be built by calling that closure (see `forEachRow`).
///
/// nonisolated: also compiled into the watch tests, which have no default isolation.
nonisolated enum ViewTreeProbe {
    /// The first value of type `T` in `value`, itself included.
    ///
    /// Depth-capped rather than unbounded: SwiftUI trees hold environment
    /// boxes and closures whose mirrors go a long way down. The cap is roomy
    /// because nesting adds up fast — the activity rows sit ~15 levels in,
    /// under a `ScrollView` and three paddings.
    static func first<T>(_ type: T.Type, in value: Any, depth: Int = 24) -> T? {
        if let match = value as? T { return match }
        guard depth > 0 else { return nil }
        for child in Mirror(reflecting: value).children {
            if let match = first(type, in: child.value, depth: depth - 1) { return match }
        }
        return nil
    }

    /// The first `ScrollView` in `value`: the part of a screen the crown or
    /// a swipe can push off it.
    ///
    /// Matched on the type's name because a `ScrollView`'s type spells out the
    /// whole of its content — naming it would mean rewriting the layout inside
    /// the test on every tweak, which is how a structural pin stops pinning
    /// anything.
    static func scrolledRegion(in value: Any, depth: Int = 24) -> Any? {
        if String(describing: type(of: value)).hasPrefix("ScrollView<") { return value }
        guard depth > 0 else { return nil }
        for child in Mirror(reflecting: value).children {
            if let found = scrolledRegion(in: child.value, depth: depth - 1) { return found }
        }
        return nil
    }

    /// Whether a value of type `T` appears anywhere in `value`.
    static func contains<T>(_ type: T.Type, in value: Any) -> Bool {
        first(type, in: value) != nil
    }

    /// The row a `ForEach` in `value` would build for `element`.
    ///
    /// The rows themselves are never in the tree — `ForEach` keeps `data` and
    /// a `(Element) -> Row` closure and calls it during layout. Calling that
    /// closure here builds one row exactly as the screen would, tap action
    /// included, which is what makes a row's behaviour assertable at all.
    ///
    /// A `ForEach` found without its closure records an issue at the caller:
    /// the SDK moved it, and every test reading a row would otherwise see
    /// « no such row ».
    static func forEachRow<Element, ID: Hashable, Row>(
        _ element: Element,
        of forEach: ForEach<[Element], ID, Row>.Type,
        in value: Any,
        sourceLocation: SourceLocation = #_sourceLocation
    ) -> Row? {
        guard let rows = first(forEach, in: value) else { return nil }
        guard let build = rowBuilder(of: rows) else {
            Issue.record(Comment(rawValue: SDKAssumption.forEachContent), sourceLocation: sourceLocation)
            return nil
        }
        return build(element)
    }

    /// The closure `forEach` builds its rows with: SwiftUI keeps it in a
    /// private stored property, `content`, which only `Mirror` reaches.
    /// `nil` when this SDK no longer keeps it there.
    static func rowBuilder<Element, ID: Hashable, Row>(
        of forEach: ForEach<[Element], ID, Row>
    ) -> ((Element) -> Row)? {
        Mirror(reflecting: forEach).children.first { $0.label == "content" }?.value as? (Element) -> Row
    }

    /// What the probe takes for granted about SwiftUI's private layout, as
    /// the failures name it. `ViewTreeProbeTests` checks each on a tree of
    /// its own, so an SDK that breaks one fails there by name.
    enum SDKAssumption {
        static let storedChildren = """
            ViewTreeProbe assumes that a SwiftUI container, a modifier and a branch of a view builder keep \
            their content as stored properties `Mirror` can walk. This SDK does not: update \
            FouleeTests/ViewTreeProbe.swift before trusting the tests that use it.
            """
        static let forEachContent = """
            ViewTreeProbe assumes that `ForEach` keeps its row builder in a stored property named \
            « content », of type `(Element) -> Row`. This SDK does not: update `ViewTreeProbe.rowBuilder` \
            in FouleeTests/ViewTreeProbe.swift.
            """
        static let scrollViewName = """
            ViewTreeProbe assumes that a `ScrollView`'s type is spelled « ScrollView<…> » and sits in the \
            tree `Mirror` walks. This SDK does not: update `ViewTreeProbe.scrolledRegion` in \
            FouleeTests/ViewTreeProbe.swift.
            """
    }
}
