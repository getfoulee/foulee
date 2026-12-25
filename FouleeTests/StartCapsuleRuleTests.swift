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
}
