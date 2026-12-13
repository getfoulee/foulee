import SwiftUI
import Testing
@testable import FouleeWatch

/// A screen's pinned action spans the screen, however short its content
/// (#1080).
@Suite("Watch pinned action")
@MainActor
struct WatchPinnedActionTests {
    @Test("A short recap still gives the pinned button the whole screen")
    func shortContentFillsTheScreen() throws {
        let screen = CGSize(width: 208, height: 248)
        let view = Text("0 séries")
            .pinnedAction { Button("Terminer") {} }
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(screen)
        let image = try #require(renderer.uiImage)
        #expect(image.size == screen)
    }
}
