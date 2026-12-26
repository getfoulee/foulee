import Dependencies
import FouleeDomain
import SwiftUI
import Testing
import UIKit
@testable import Foulee

/// The router as SwiftUI drives it, in a real window: `HomeRouterTests` calls
/// `appeared()` and `dismissed()` by hand, here the presentations do.
@Suite("Home presentations, on screen", .serialized)
struct HomePresentationsTests {
    @Test("What waits in line opens once SwiftUI has put away the one before", arguments: [
        (HomePresentation.sheet(.settings), HomePresentation.sheet(.weather)),
        (.sheet(.settings), .cover(.mirror)),
        (.cover(.mirror), .sheet(.settings))
    ])
    func nextOpensAfterTheDismissal(first: HomePresentation, next: HomePresentation) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let router = withDependencies { $0.date = .constant(referenceNoon) } operation: { HomeRouter() }
        var drawn: [HomePresentation] = []
        var closed: [HomePresentation?] = []
        let home = Color.clear.homePresentations(
            of: router,
            onClosed: { closed.append($0) },
            cover: { cover in Color.clear.onAppear { drawn.append(.cover(cover)) } },
            sheet: { sheet in Color.clear.onAppear { drawn.append(.sheet(sheet)) } }
        )
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: home)
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        router.open(first)
        await waitUntil { drawn == [first] }
        router.open(next)
        #expect(router.presented == first)

        router.close()
        // Leaving: nothing rises before SwiftUI says it is gone.
        #expect(router.presented == nil)
        await waitUntil { drawn == [first, next] }
        #expect(closed == [first])
        #expect(router.presented == next)
    }
}
