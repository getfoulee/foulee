import Foundation
import Testing
@testable import FouleeWatch

/// The screen's corners, which the sport's border follows (#1285).
@Suite("Watch screen shape")
struct WatchScreenShapeTests {
    @Test("Every supported screen has its own rounded corner", arguments: [
        (CGFloat(162), CGFloat(27.5)),
        (176, 37.5),
        (184, 33),
        (187, 44.5),
        (198, 40.5),
        (205, 54),
        (208, 50.5),
        (211, 57)
    ])
    func knownScreen(width: CGFloat, radius: CGFloat) {
        #expect(WatchScreenShape.cornerRadius(forScreenWidth: width) == radius)
    }

    @Test("A screen not in the list takes its nearest neighbour's corner, never a square one")
    func unknownScreen() {
        #expect(WatchScreenShape.cornerRadius(forScreenWidth: 225) == 57)
        #expect(WatchScreenShape.cornerRadius(forScreenWidth: 150) == 27.5)
        #expect(WatchScreenShape.cornerRadius(forScreenWidth: 0) > 0)
    }

    @Test("The screen this runs on has rounded corners")
    func currentScreen() {
        #expect(WatchScreenShape.outline.cornerSize.width > 0)
    }
}
