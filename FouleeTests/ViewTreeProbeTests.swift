import SwiftUI
import Testing

/// What `ViewTreeProbe` takes for granted about SwiftUI's private layout,
/// checked on trees built here. The probe reads SwiftUI's internals by
/// `Mirror`; an SDK that moves them makes it find nothing, and a test that
/// asserts « this screen is not shown » would then pass for the wrong reason.
/// These fail first, and say which assumption fell.
///
/// Compiled into the phone's and the watch's suites: each runs on its own SDK.
@MainActor
@Suite("ViewTreeProbe's assumptions about the SDK")
struct ViewTreeProbeTests {
    private struct Marker: View {
        let name: String
        var body: some View { Text(name) }
    }

    @ViewBuilder
    private func branch(_ isMarked: Bool) -> some View {
        if isMarked {
            Marker(name: "branch")
        } else {
            Text("Nothing")
        }
    }

    @Test("A view is found under containers and modifiers")
    func walksContainersAndModifiers() {
        let tree = ScrollView {
            VStack {
                Text("Title")
                Marker(name: "nested").padding().opacity(0.5)
            }
        }
        #expect(
            ViewTreeProbe.first(Marker.self, in: tree)?.name == "nested",
            Comment(rawValue: ViewTreeProbe.SDKAssumption.storedChildren)
        )
    }

    @Test("Only the branch a view builder took is in the tree")
    func walksTheBranchTaken() {
        #expect(
            ViewTreeProbe.contains(Marker.self, in: branch(true)),
            Comment(rawValue: ViewTreeProbe.SDKAssumption.storedChildren)
        )
        #expect(!ViewTreeProbe.contains(Marker.self, in: branch(false)))
    }

    @Test("A ForEach hands over the closure that builds its rows")
    func forEachKeepsItsRowBuilder() throws {
        let rows = ForEach(["a", "b"], id: \.self) { Marker(name: $0) }
        let build = try #require(
            ViewTreeProbe.rowBuilder(of: rows),
            Comment(rawValue: ViewTreeProbe.SDKAssumption.forEachContent)
        )
        #expect(build("b").name == "b")
        // The same through the tree, as the screens' tests read it.
        let row = ViewTreeProbe.forEachRow("a", of: ForEach<[String], String, Marker>.self, in: VStack { rows })
        #expect(row?.name == "a")
    }

    @Test("A ScrollView is found by its type's name")
    func findsTheScrolledRegion() {
        let tree = VStack { ScrollView { Marker(name: "scrolled") } }
        let scrolled = ViewTreeProbe.scrolledRegion(in: tree)
        #expect(scrolled != nil, Comment(rawValue: ViewTreeProbe.SDKAssumption.scrollViewName))
        #expect(scrolled.map { ViewTreeProbe.contains(Marker.self, in: $0) } == true)
    }
}
