import Testing
@testable import Foulee

@Suite("Start capsule rule")
struct StartCapsuleRuleTests {
    @Test("The capsule shows once the hero's button has scrolled away")
    func scrolledAway() {
        var rule = StartCapsuleRule()
        #expect(rule.isHeroVisible)
        rule.heroChanged(visible: false)
        #expect(!rule.isHeroVisible)
        rule.heroChanged(visible: true)
        #expect(rule.isHeroVisible)
    }

    @Test("A button that leaves only during the bounce never brings the capsule")
    func bounce() {
        var rule = StartCapsuleRule()
        rule.pageChanged(pastEnd: true)
        rule.heroChanged(visible: false)
        #expect(rule.isHeroVisible)
        rule.heroChanged(visible: true)
        rule.pageChanged(pastEnd: false)
        #expect(rule.isHeroVisible)
    }

    @Test("A button still away when the bounce ends brings the capsule then")
    func awayAfterTheBounce() {
        var rule = StartCapsuleRule()
        rule.pageChanged(pastEnd: true)
        rule.heroChanged(visible: false)
        rule.pageChanged(pastEnd: false)
        #expect(!rule.isHeroVisible)
    }

    @Test("The bounce does not take away a capsule already there")
    func bounceKeepsTheCapsule() {
        var rule = StartCapsuleRule()
        rule.heroChanged(visible: false)
        rule.pageChanged(pastEnd: true)
        #expect(!rule.isHeroVisible)
        rule.pageChanged(pastEnd: false)
        #expect(!rule.isHeroVisible)
    }

    /// The home as measured on an iPhone 17e: 1 066 points of page in the
    /// 683 left between a 47-point top inset and the capsule's.
    @Test("The page is past its end beyond its resting offset, and not at it", arguments: [
        (-47.0, false), (0.0, false), (336.0, false), (337.0, false), (338.0, true), (395.0, true), (555.0, true)
    ])
    func pastEnd(offset: Double, expected: Bool) {
        #expect(StartCapsuleRule.isPastEnd(offset: offset, contentHeight: 1_066, containerHeight: 683, topInset: 47) == expected)
    }
}
