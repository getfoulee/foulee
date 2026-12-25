import Testing
@testable import Foulee

@Suite("Start capsule rule")
struct StartCapsuleRuleTests {
    @Test("The capsule comes once the page rests with the hero's button away")
    func scrolledAway() {
        var rule = StartCapsuleRule()
        rule.pageChanged(atRest: false)
        rule.heroChanged(visible: false)
        #expect(rule.isHeroVisible)
        rule.pageChanged(atRest: true)
        #expect(!rule.isHeroVisible)
    }

    @Test("A button that leaves only during the bounce never brings the capsule")
    func bounce() {
        var rule = StartCapsuleRule()
        rule.pageChanged(atRest: false)
        rule.heroChanged(visible: false)
        rule.heroChanged(visible: true)
        rule.pageChanged(atRest: true)
        #expect(rule.isHeroVisible)
    }

    @Test("The button coming back hides the capsule at once, the page still moving")
    func comesBack() {
        var rule = StartCapsuleRule()
        rule.heroChanged(visible: false)
        #expect(!rule.isHeroVisible)
        rule.pageChanged(atRest: false)
        rule.heroChanged(visible: true)
        #expect(rule.isHeroVisible)
    }

    @Test("A bounce does not take away a capsule already there")
    func bounceKeepsTheCapsule() {
        var rule = StartCapsuleRule()
        rule.heroChanged(visible: false)
        rule.pageChanged(atRest: false)
        #expect(!rule.isHeroVisible)
        rule.pageChanged(atRest: true)
        #expect(!rule.isHeroVisible)
    }

    @Test("A button that leaves a page at rest brings the capsule at once")
    func leavesAtRest() {
        var rule = StartCapsuleRule()
        rule.heroChanged(visible: false)
        #expect(!rule.isHeroVisible)
    }

    /// The owner's iPhone: the button starts at 411 in a page that shows 778
    /// points and scrolls 308. A third of 778 is 259.33.
    @Test("The button is away once it has reached the upper third of what shows", arguments: [
        (0.0, false), (151.0, false), (152.0, true), (308.0, true), (500.0, true), (-80.0, false)
    ])
    func away(scrolled: Double, expected: Bool) {
        #expect(StartCapsuleRule.isAway(top: 411, scrolled: scrolled, visible: 778) == expected)
    }

    @Test("A button not laid out yet is not away")
    func notLaidOut() {
        #expect(!StartCapsuleRule.isAway(top: nil, scrolled: 500, visible: 778))
    }
}
